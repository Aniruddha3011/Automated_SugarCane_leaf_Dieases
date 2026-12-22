"""
Centralized Configuration Module for Sugarcane Leaf Disease Classification.
Avoids hardcoding class labels, paths, and constants across the codebase.
"""

import os
import random
from pathlib import Path
from typing import Dict, Any, Optional
import numpy as np
import torch
import yaml

# Root directory of the project
BASE_DIR = Path(__file__).resolve().parent.parent.parent

# Project Metadata
PROJECT_TITLE = "Deep Learning Framework for Sugarcane Leaf Disease Classification"

# Centralized Class Definitions (5 Classes)
CLASS_NAMES = [
    "Healthy",
    "Mosaic",
    "Red Rot",
    "Rust",
    "Yellow Disease"
]

NUM_CLASSES = 5

# Explicit Folder to Class Index Mapping (Do not rely on alphabetical ordering)
CLASS_TO_IDX = {
    "healthy": 0,
    "mosaic": 1,
    "red_rot": 2,
    "rust": 3,
    "yellow": 4
}

IDX_TO_CLASS = {
    0: "Healthy",
    1: "Mosaic",
    2: "Red Rot",
    3: "Rust",
    4: "Yellow Disease"
}

# Directory Folder Name Mappings to Centralized Class Index
FOLDER_TO_IDX = CLASS_TO_IDX
IDX_TO_FOLDER = {v: k for k, v in FOLDER_TO_IDX.items()}

# Default Paths
DATASET_DIR = BASE_DIR / "dataset"
RAW_DATA_DIR = DATASET_DIR / "raw"
TRAIN_DATA_DIR = DATASET_DIR / "train"
VAL_DATA_DIR = DATASET_DIR / "validation"
TEST_DATA_DIR = DATASET_DIR / "test"

REPORTS_DIR = BASE_DIR / "reports"
PREPROCESSING_REPORTS_DIR = REPORTS_DIR / "preprocessing"
TRAINING_REPORTS_DIR = REPORTS_DIR / "training"
EVALUATION_REPORTS_DIR = REPORTS_DIR / "evaluation"

MODELS_DIR = BASE_DIR / "models"
CHECKPOINTS_DIR = MODELS_DIR / "checkpoints"
EXPERIMENTS_DIR = BASE_DIR / "experiments"

# Image & Data Pipeline Specifications
IMAGE_SIZE = (224, 224)
IMAGE_HEIGHT = 224
IMAGE_WIDTH = 224
BATCH_SIZE = 32
NUM_WORKERS = 0  # Default 0 on Windows for stability
PIN_MEMORY = True
RANDOM_SEED = 42

ALLOWED_EXTENSIONS = {".jpg", ".jpeg", ".png", ".bmp", ".webp"}
NON_IMAGE_EXTENSIONS = {".gitkeep", ".txt", ".csv", ".json", ".xml", ".md", ".yaml", ".yml"}

# Normalization constants (ImageNet defaults)
IMAGENET_MEAN = [0.485, 0.456, 0.406]
IMAGENET_STD = [0.229, 0.224, 0.225]

# Augmentation Parameters
AUGMENTATION_CONFIG = {
    "horizontal_flip_p": 0.5,
    "rotation_degrees": 15,
    "brightness": 0.2,
    "contrast": 0.2,
    "saturation": 0.2,
    "hue": 0.05,
    "random_resized_crop_scale": (0.8, 1.0)
}

# Baseline Training Hyperparameters
DEFAULT_TRAIN_CONFIG = {
    "epochs": 30,
    "learning_rate": 0.001,
    "weight_decay": 0.0001,
    "use_class_weights": True,
    "dropout": 0.4,
    "scheduler_factor": 0.5,
    "scheduler_patience": 3,
    "scheduler_min_lr": 1e-6,
    "early_stopping_patience": 7,
    "early_stopping_min_delta": 0.0001
}


def get_device() -> torch.device:
    """Detects and returns available PyTorch device (CUDA or CPU)."""
    if torch.cuda.is_available():
        return torch.device("cuda")
    return torch.device("cpu")


def set_seed(seed: int = RANDOM_SEED) -> None:
    """Sets random seeds across random, numpy, and torch for full reproducibility."""
    random.seed(seed)
    np.random.seed(seed)
    torch.manual_seed(seed)
    if torch.cuda.is_available():
        torch.cuda.manual_seed(seed)
        torch.cuda.manual_seed_all(seed)
        torch.backends.cudnn.deterministic = True
        torch.backends.cudnn.benchmark = False


def verify_class_mapping(mapping: Dict[str, int]) -> bool:
    """
    Explicitly verifies that a class-to-index mapping matches CLASS_TO_IDX exactly.
    Raises ValueError / RuntimeError if there is any mismatch.
    """
    if mapping != CLASS_TO_IDX:
        raise ValueError(
            f"Class mapping mismatch!\n"
            f"Expected: {CLASS_TO_IDX}\n"
            f"Got:      {mapping}\n"
            f"Please verify folder naming and class indices."
        )
    return True


def load_yaml_config(config_path: Optional[str | Path] = None) -> dict:
    """Load configuration from a YAML file."""
    if config_path is None:
        config_path = BASE_DIR / "ml" / "configs" / "dataset_config.yaml"
    
    config_path = Path(config_path)
    if not config_path.exists():
        raise FileNotFoundError(f"Configuration file not found at: {config_path}")
        
    with open(config_path, "r", encoding="utf-8") as f:
        return yaml.safe_load(f)
