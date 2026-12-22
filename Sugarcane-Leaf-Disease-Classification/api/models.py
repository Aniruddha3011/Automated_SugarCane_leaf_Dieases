"""
SQLAlchemy Database Models for Predictions.
"""

from datetime import datetime
from sqlalchemy import Column, Integer, String, Float, DateTime
from .database import Base


class Prediction(Base):
    """Stores inference records."""
    __tablename__ = "predictions"

    id = Column(Integer, primary_key=True, index=True, autoincrement=True)
    clerk_user_id = Column(String(128), index=True, nullable=True)
    image_name = Column(String(255), nullable=False)
    predicted_class = Column(String(100), nullable=False)
    confidence = Column(Float, nullable=False)
    model_name = Column(String(100), nullable=False)
    created_at = Column(DateTime, default=datetime.utcnow)
