"""
Database Configuration Module for Sugarcane Leaf Disease Classification.
Configures PostgreSQL as the primary and active production database.
"""

import os
from pathlib import Path
from dotenv import load_dotenv
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker, declarative_base
from ml.src.utils import setup_logger

logger = setup_logger("APIDatabase")

# Load environment variables from .env
load_dotenv()

DATABASE_URL = os.getenv("DATABASE_URL")

if not DATABASE_URL:
    error_msg = (
        "DATABASE_URL environment variable is missing. "
        "Please define DATABASE_URL in .env (e.g., postgresql://postgres:<password>@localhost:5432/sugarcane_disease_db)"
    )
    logger.error(error_msg)
    raise ValueError(error_msg)

# Normalize postgres:// to postgresql:// for SQLAlchemy 1.4+ / 2.0+
if DATABASE_URL.startswith("postgres://"):
    DATABASE_URL = DATABASE_URL.replace("postgres://", "postgresql://", 1)

try:
    engine = create_engine(DATABASE_URL, pool_pre_ping=True)
    # Test connection immediately
    with engine.connect() as conn:
        logger.info("PostgreSQL connection established successfully.")
except Exception as e:
    logger.error(f"Failed to connect to PostgreSQL database: {e}")
    raise

SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
Base = declarative_base()


def get_db():
    """Dependency that provides a transactional database session."""
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
