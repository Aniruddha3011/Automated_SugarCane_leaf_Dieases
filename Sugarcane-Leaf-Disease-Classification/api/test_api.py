"""
Automated Test Suite for FastAPI Backend Endpoints and Prediction Pipeline.
"""

import io
from pathlib import Path
from PIL import Image
import pytest
from fastapi.testclient import TestClient

from .main import app
from ml.src.config import BASE_DIR, CLASS_NAMES

client = TestClient(app)


def test_health_endpoint():
    """Validates /health endpoint."""
    response = client.get("/health")
    assert response.status_code == 200, f"Expected 200, got {response.status_code}"
    data = response.json()
    assert data["status"] == "healthy"
    assert "active_model" in data
    assert data["num_classes"] == 5
    assert data["classes"] == CLASS_NAMES
    print("[PASSED] /health endpoint test.")


def test_frontend_serving():
    """Validates / serves index.html."""
    response = client.get("/")
    assert response.status_code == 200
    assert "text/html" in response.headers.get("content-type", "")
    print("[PASSED] / static frontend serving test.")


def test_predict_endpoint_with_image():
    """Validates /predict with sample sugarcane test image."""
    test_dir = BASE_DIR / "dataset" / "test"
    sample_img_path = None
    for ext in ("*.jpg", "*.jpeg", "*.png", "*.JPG", "*.JPEG", "*.PNG", "*.*"):
        for p in test_dir.rglob(ext):
            if p.is_file():
                sample_img_path = p
                break
        if sample_img_path:
            break
    assert sample_img_path is not None, "No test image found"

    with open(sample_img_path, "rb") as f:
        response = client.post(
            "/predict?explain=true",
            files={"file": ("test_leaf.jpg", f, "image/jpeg")}
        )

    assert response.status_code == 200, f"Expected 200, got {response.status_code}: {response.text}"
    data = response.json()
    assert "prediction_id" in data
    assert data["predicted_class"] in CLASS_NAMES
    assert 0.0 <= data["confidence"] <= 1.0
    assert "probabilities" in data
    assert len(data["probabilities"]) == 5
    assert data["gradcam_base64"] is not None
    assert data["gradcam_base64"].startswith("data:image/png;base64,")
    print(f"[PASSED] /predict test with Grad-CAM. Predicted: {data['predicted_class']} ({data['confidence']*100:.1f}%)")

    # Test history endpoint
    pred_id = data["prediction_id"]
    hist_response = client.get("/predictions?limit=10")
    assert hist_response.status_code == 200
    hist_data = hist_response.json()
    assert len(hist_data) > 0
    assert any(r["id"] == pred_id for r in hist_data)
    print(f"[PASSED] /predictions history listing test.")

    # Test single prediction detail
    single_response = client.get(f"/predictions/{pred_id}")
    assert single_response.status_code == 200
    single_data = single_response.json()
    assert single_data["id"] == pred_id
    assert single_data["predicted_class"] == data["predicted_class"]
    print(f"[PASSED] /predictions/{pred_id} detail retrieval test.")


def run_all_api_tests():
    print("=" * 60)
    print("RUNNING FASTAPI END-TO-END TEST SUITE")
    print("=" * 60)
    test_health_endpoint()
    test_frontend_serving()
    test_predict_endpoint_with_image()
    print("=" * 60)
    print("ALL API ENDPOINTS TESTED AND VERIFIED SUCCESSFULLY!")
    print("=" * 60)


if __name__ == "__main__":
    run_all_api_tests()
