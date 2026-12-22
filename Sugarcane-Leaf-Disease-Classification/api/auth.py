"""
Clerk JWT Verification Module for FastAPI.
Verifies Bearer session JWTs cryptographically against Clerk's JWKS endpoint.
"""

import base64
import os
import time
from dataclasses import dataclass
from typing import Any, Dict, Optional

import httpx
import jwt
from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from jwt import PyJWK

from ml.src.utils import setup_logger

logger = setup_logger("ClerkAuth")

_bearer_scheme = HTTPBearer(auto_error=False)


@dataclass(frozen=True)
class ClerkUser:
    """Verified identity extracted from a Clerk session JWT."""
    user_id: str
    session_id: Optional[str] = None
    issuer: Optional[str] = None


def derive_issuer_from_publishable_key(publishable_key: str) -> Optional[str]:
    """
    Derives the Clerk Frontend API issuer URL from a Clerk publishable key
    (format: pk_test_<base64-domain>$ or pk_live_<base64-domain>$).
    """
    if not publishable_key or "_" not in publishable_key:
        return None
    parts = publishable_key.split("_", 2)
    if len(parts) != 3:
        return None
    encoded = parts[2].strip()
    # Pad base64 string if needed
    padded = encoded + "=" * (-len(encoded) % 4)
    try:
        decoded = base64.b64decode(padded).decode("utf-8").rstrip("$")
        if decoded:
            return f"https://{decoded}"
    except Exception:
        return None
    return None


class ClerkJWKSClient:
    """Caches Clerk JWKS keys in memory with TTL and key-rotation refresh."""

    def __init__(self, ttl_seconds: int = 3600):
        self.ttl_seconds = ttl_seconds
        self._keys: Dict[str, Any] = {}
        self._fetched_at: float = 0.0

    def _resolve_issuer_and_jwks(self) -> tuple[str, str]:
        issuer = os.getenv("CLERK_ISSUER", "").strip().rstrip("/")
        jwks_url = os.getenv("CLERK_JWKS_URL", "").strip()
        pub_key = os.getenv("CLERK_PUBLISHABLE_KEY", "").strip()

        if not issuer and pub_key:
            derived = derive_issuer_from_publishable_key(pub_key)
            if derived:
                issuer = derived.rstrip("/")

        if not jwks_url and issuer:
            jwks_url = f"{issuer}/.well-known/jwks.json"

        return issuer, jwks_url

    def _fetch_jwks(self, jwks_url: str) -> Dict[str, Any]:
        try:
            with httpx.Client(timeout=5.0) as client:
                resp = client.get(jwks_url)
                resp.raise_for_status()
                data = resp.json()
        except Exception as exc:
            logger.error(f"Unable to fetch Clerk JWKS: {exc}")
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="Authentication verification service unavailable.",
            )

        keys = {
            k["kid"]: PyJWK.from_dict(k).key
            for k in data.get("keys", [])
            if "kid" in k
        }
        if not keys:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="No signing keys returned by authentication provider.",
            )
        self._keys = keys
        self._fetched_at = time.time()
        return keys

    def get_signing_key(self, kid: str, jwks_url: str) -> Any:
        now = time.time()
        if not self._keys or (now - self._fetched_at) > self.ttl_seconds:
            self._fetch_jwks(jwks_url)

        if kid not in self._keys:
            # Refresh once in case Clerk rotated keys
            self._fetch_jwks(jwks_url)

        key = self._keys.get(kid)
        if key is None:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid token signing key.",
                headers={"WWW-Authenticate": "Bearer"},
            )
        return key


_jwks_client = ClerkJWKSClient()


def verify_clerk_token(token: str) -> ClerkUser:
    """Cryptographically verifies a Clerk session JWT and extracts the user ID."""
    issuer, jwks_url = _jwks_client._resolve_issuer_and_jwks()
    if not issuer or not jwks_url:
        logger.error(
            "Clerk issuer/JWKS is not configured. Set CLERK_ISSUER or CLERK_PUBLISHABLE_KEY."
        )
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Authentication is not configured on the server.",
        )

    try:
        unverified_header = jwt.get_unverified_header(token)
        kid = unverified_header.get("kid")
        if not kid:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Malformed authentication token.",
                headers={"WWW-Authenticate": "Bearer"},
            )

        signing_key = _jwks_client.get_signing_key(kid, jwks_url)

        decode_options = {
            "require": ["exp", "sub", "iss"],
            "verify_signature": True,
            "verify_exp": True,
            "verify_nbf": True,
            "verify_iat": True,
            "verify_iss": True,
        }

        payload = jwt.decode(
            token,
            signing_key,
            algorithms=["RS256"],
            issuer=issuer,
            leeway=10,
            options=decode_options,
        )
    except HTTPException:
        raise
    except jwt.ExpiredSignatureError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authentication token has expired.",
            headers={"WWW-Authenticate": "Bearer"},
        )
    except jwt.InvalidIssuerError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid token issuer.",
            headers={"WWW-Authenticate": "Bearer"},
        )
    except jwt.InvalidTokenError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid authentication token.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    authorized_parties = os.getenv("CLERK_AUTHORIZED_PARTIES", "").strip()
    if authorized_parties:
        allowed = {p.strip() for p in authorized_parties.split(",") if p.strip()}
        azp = payload.get("azp")
        if azp and azp not in allowed:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Token authorized party is not permitted.",
                headers={"WWW-Authenticate": "Bearer"},
            )

    user_id = payload.get("sub")
    if not user_id or not isinstance(user_id, str):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authentication token missing user identity.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    return ClerkUser(
        user_id=user_id,
        session_id=payload.get("sid"),
        issuer=payload.get("iss"),
    )


async def get_current_user(
    credentials: Optional[HTTPAuthorizationCredentials] = Depends(_bearer_scheme),
) -> ClerkUser:
    """FastAPI dependency enforcing a valid Clerk Bearer token."""
    if credentials is None or credentials.scheme.lower() != "bearer" or not credentials.credentials:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authorization Bearer token is required.",
            headers={"WWW-Authenticate": "Bearer"},
        )
    return verify_clerk_token(credentials.credentials)
