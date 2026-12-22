"""
FastAPI Application for Sugarcane Leaf Disease Classification.
Provides prediction endpoints, Grad-CAM visualization, database history, and serves the web frontend.
"""

import io
import base64
from pathlib import Path
from typing import List
from contextlib import asynccontextmanager

import torch
from fastapi import FastAPI, File, UploadFile, Depends, HTTPException, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from fastapi.responses import FileResponse, JSONResponse
from sqlalchemy import inspect, text
from sqlalchemy.orm import Session
from PIL import Image

from .auth import ClerkUser, get_current_user
from .database import engine, Base, get_db
from .models import Prediction
from .schemas import PredictionResponse, PredictionHistoryItem, HealthResponse
from ml.src.predict import SugarcanePredictor, predict_image
from ml.src.gradcam import generate_gradcam_for_image, get_target_layer_for_model, GradCAM, overlay_heatmap_on_image
from ml.src.transforms import get_val_transforms, ensure_rgb
from ml.src.config import BASE_DIR, CLASS_NAMES
from ml.src.utils import setup_logger

logger = setup_logger("API")

# Create database tables automatically and apply non-destructive column check
Base.metadata.create_all(bind=engine)


def _ensure_clerk_user_column():
    """Non-destructively adds clerk_user_id column if upgrading an existing DB."""
    try:
        inspector = inspect(engine)
        if "predictions" in inspector.get_table_names():
            cols = {col["name"] for col in inspector.get_columns("predictions")}
            if "clerk_user_id" not in cols:
                with engine.begin() as conn:
                    conn.execute(
                        text("ALTER TABLE predictions ADD COLUMN clerk_user_id VARCHAR(128)")
                    )
                    conn.execute(
                        text(
                            "CREATE INDEX IF NOT EXISTS ix_predictions_clerk_user_id "
                            "ON predictions (clerk_user_id)"
                        )
                    )
    except Exception as exc:
        logger.warning(f"Could not verify clerk_user_id column: {exc}")


_ensure_clerk_user_column()


@asynccontextmanager
async def lifespan(app: FastAPI):
    # Pre-warm model on startup
    logger.info("Initializing and pre-warming ML model...")
    try:
        predictor = SugarcanePredictor.get_instance()
        logger.info(f"ML Model pre-warmed: {predictor.model_name}")
    except Exception as e:
        logger.error(f"Failed to load ML model: {e}")
    yield


app = FastAPI(
    title="Sugarcane Leaf Disease Classification API",
    description="End-to-End Deep Learning Framework for 5-Class Sugarcane Leaf Disease Classification with Explainability.",
    version="1.0.0",
    lifespan=lifespan
)

# CORS middleware for frontend flexibility
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Static files for frontend
static_dir = Path(__file__).resolve().parent / "static"
static_dir.mkdir(parents=True, exist_ok=True)
app.mount("/static", StaticFiles(directory=static_dir), name="static")


@app.get("/", response_class=FileResponse)
async def serve_frontend():
    """Serves the interactive web interface."""
    index_html = static_dir / "index.html"
    if index_html.exists():
        return FileResponse(index_html)
    return JSONResponse({
        "message": "Sugarcane Leaf Disease Classification API is online.",
        "docs_url": "/docs"
    })


@app.get("/health", response_model=HealthResponse)
async def health_check():
    """Health check endpoint returning active model state."""
    predictor = SugarcanePredictor.get_instance()
    return HealthResponse(
        status="healthy",
        active_model=predictor.model_name,
        checkpoint=predictor.checkpoint_name,
        num_classes=len(CLASS_NAMES),
        classes=CLASS_NAMES
    )


@app.post("/predict", response_model=PredictionResponse)
async def predict_leaf(
    file: UploadFile = File(...),
    explain: bool = False,
    current_user: ClerkUser = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    """
    Receives sugarcane leaf image, executes inference with active model,
    saves record to database, and returns prediction details.
    """
    if not file.content_type.startswith("image/"):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Uploaded file must be a valid image (JPEG, PNG, WebP)."
        )

    try:
        contents = await file.read()
        img = Image.open(io.BytesIO(contents))
        img = ensure_rgb(img)
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Corrupted or invalid image file: {str(e)}"
        )

    predictor = SugarcanePredictor.get_instance()
    result = predictor.predict(img)

    # Optional Grad-CAM base64 encoding
    gradcam_b64 = None
    if explain:
        try:
            device = predictor.device
            model = predictor.model
            target_layer = get_target_layer_for_model(model)
            grad_cam = GradCAM(model, target_layer)
            transform = get_val_transforms()
            tensor = transform(img).unsqueeze(0).to(device)

            with torch.enable_grad():
                output = model(tensor)
                pred_idx = result["top_label_idx"]
                heatmap = grad_cam.generate_heatmap(tensor, target_class=pred_idx)
            grad_cam.remove_hooks()

            overlay_img = overlay_heatmap_on_image(img, heatmap)
            buf = io.BytesIO()
            overlay_img.save(buf, format="PNG")
            gradcam_b64 = "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode("utf-8")
        except Exception as err:
            logger.warning(f"Grad-CAM generation failed: {err}")

    # Save to Database scoped to verified Clerk user
    db_record = Prediction(
        clerk_user_id=current_user.user_id,
        image_name=file.filename or "uploaded_leaf.jpg",
        predicted_class=result["predicted_class"],
        confidence=result["confidence"],
        model_name=result["model_name"]
    )
    db.add(db_record)
    db.commit()
    db.refresh(db_record)

    return PredictionResponse(
        prediction_id=db_record.id,
        image_name=db_record.image_name,
        predicted_class=db_record.predicted_class,
        confidence=db_record.confidence,
        model_name=db_record.model_name,
        probabilities=result["probabilities"],
        gradcam_base64=gradcam_b64,
        created_at=db_record.created_at
    )


@app.get("/predictions", response_model=List[PredictionHistoryItem])
async def get_predictions(
    limit: int = 50,
    current_user: ClerkUser = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    """Retrieves recent prediction history records for the authenticated user."""
    records = (
        db.query(Prediction)
        .filter(Prediction.clerk_user_id == current_user.user_id)
        .order_by(Prediction.created_at.desc())
        .limit(limit)
        .all()
    )
    return records


@app.get("/predictions/{prediction_id}", response_model=PredictionHistoryItem)
async def get_prediction_by_id(
    prediction_id: int,
    current_user: ClerkUser = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    """Retrieves a single prediction by its ID if owned by the authenticated user."""
    record = (
        db.query(Prediction)
        .filter(
            Prediction.id == prediction_id,
            Prediction.clerk_user_id == current_user.user_id,
        )
        .first()
    )
    if not record:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Prediction with ID {prediction_id} not found."
        )
    return record
