"""
Pytest suite for Clerk JWT verification and user data isolation in FastAPI.
"""

import io
import os
import time
from unittest.mock import patch

import jwt
import pytest
from cryptography.hazmat.primitives.asymmetric import rsa
from fastapi.testclient import TestClient
from PIL import Image
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker

# Configure an isolated in-memory/temp SQLite DB before importing api.main
os.environ.setdefault("DATABASE_URL", "sqlite:///./test_clerk_auth.db")
os.environ["CLERK_ISSUER"] = "https://clerk.test.example"

from api import auth as clerk_auth  # noqa: E402
from api.database import Base, get_db  # noqa: E402
from api.main import app  # noqa: E402
from api.models import Prediction  # noqa: E402

# Generate a deterministic test RSA keypair
_PRIVATE_KEY = rsa.generate_private_key(public_exponent=65537, key_size=2048)
_PUBLIC_KEY = _PRIVATE_KEY.public_key()
_TEST_KID = "test-kid-1"


def _make_token(
    sub: str = "user_clerk_A",
    iss: str = "https://clerk.test.example",
    exp_offset: int = 300,
) -> str:
    now = int(time.time())
    payload = {
        "sub": sub,
        "iss": iss,
        "iat": now - 10,
        "nbf": now - 10,
        "exp": now + exp_offset,
        "sid": "sess_test_123",
    }
    return jwt.encode(
        payload,
        _PRIVATE_KEY,
        algorithm="RS256",
        headers={"kid": _TEST_KID},
    )


def _sample_image_bytes() -> bytes:
    buf = io.BytesIO()
    Image.new("RGB", (64, 64), color=(34, 139, 34)).save(buf, format="JPEG")
    buf.seek(0)
    return buf.read()


@pytest.fixture(autouse=True)
def _mock_jwks_and_db():
    test_engine = create_engine(
        "sqlite:///./test_clerk_auth.db",
        connect_args={"check_same_thread": False},
    )
    TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=test_engine)
    Base.metadata.create_all(bind=test_engine)

    def override_get_db():
        db = TestingSessionLocal()
        try:
            yield db
        finally:
            db.close()

    app.dependency_overrides[get_db] = override_get_db

    with patch.object(
        clerk_auth._jwks_client,
        "get_signing_key",
        return_value=_PUBLIC_KEY,
    ):
        yield

    app.dependency_overrides.clear()
    Base.metadata.drop_all(bind=test_engine)


client = TestClient(app)


def test_health_is_public():
    res = client.get("/health")
    assert res.status_code == 200


def test_missing_token_rejected():
    res = client.get("/predictions")
    assert res.status_code == 401


def test_invalid_token_rejected():
    res = client.get("/predictions", headers={"Authorization": "Bearer not.a.jwt"})
    assert res.status_code == 401


def test_expired_token_rejected():
    expired = _make_token(exp_offset=-60)
    res = client.get("/predictions", headers={"Authorization": f"Bearer {expired}"})
    assert res.status_code == 401


def test_wrong_issuer_rejected():
    bad_iss = _make_token(iss="https://evil.example")
    res = client.get("/predictions", headers={"Authorization": f"Bearer {bad_iss}"})
    assert res.status_code == 401


def test_predict_and_user_isolation():
    token_a = _make_token(sub="user_A")
    token_b = _make_token(sub="user_B")

    img_bytes = _sample_image_bytes()
    res_a = client.post(
        "/predict?explain=false",
        headers={"Authorization": f"Bearer {token_a}"},
        files={"file": ("leaf_a.jpg", img_bytes, "image/jpeg")},
    )
    assert res_a.status_code == 200, res_a.text
    pred_id_a = res_a.json()["prediction_id"]

    # User A sees their prediction
    hist_a = client.get("/predictions", headers={"Authorization": f"Bearer {token_a}"})
    assert hist_a.status_code == 200
    assert any(item["id"] == pred_id_a for item in hist_a.json())

    # User B cannot see User A's prediction in history or by ID
    hist_b = client.get("/predictions", headers={"Authorization": f"Bearer {token_b}"})
    assert hist_b.status_code == 200
    assert all(item["id"] != pred_id_a for item in hist_b.json())

    detail_b = client.get(
        f"/predictions/{pred_id_a}",
        headers={"Authorization": f"Bearer {token_b}"},
    )
    assert detail_b.status_code == 404
