"""
Pydantic Validation Schemas for FastAPI Endpoints.
"""

from typing import Dict, Optional, List
from datetime import datetime
from pydantic import BaseModel, Field


class PredictionResponse(BaseModel):
    prediction_id: int
    image_name: str
    predicted_class: str
    confidence: float
    model_name: str
    probabilities: Optional[Dict[str, float]] = None
    gradcam_base64: Optional[str] = None
    created_at: Optional[datetime] = None

    class Config:
        from_attributes = True


class PredictionHistoryItem(BaseModel):
    id: int
    image_name: str
    predicted_class: str
    confidence: float
    model_name: str
    created_at: datetime

    class Config:
        from_attributes = True


class HealthResponse(BaseModel):
    status: str
    active_model: str
    checkpoint: str
    num_classes: int
    classes: List[str]
