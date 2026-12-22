"""
Utility functions for dataset validation, hashing, image checks, denormalization, and logging.
"""

import os
import hashlib
import logging
from pathlib import Path
from typing import Tuple, List, Optional, Union
import numpy as np
import torch
from PIL import Image, UnidentifiedImageError

from .config import ALLOWED_EXTENSIONS, NON_IMAGE_EXTENSIONS, BASE_DIR, IMAGENET_MEAN, IMAGENET_STD

def setup_logger(name: str, log_file: Optional[Path] = None, level=logging.INFO) -> logging.Logger:
    """Configures a standardized console and optional file logger."""
    logger = logging.getLogger(name)
    logger.setLevel(level)
    logger.handlers.clear()

    formatter = logging.Formatter(
        "[%(asctime)s] [%(levelname)s] [%(name)s] %(message)s",
        datefmt="%Y-%m-%d %H:%M:%S"
    )

    # Console Handler
    console_handler = logging.StreamHandler()
    console_handler.setFormatter(formatter)
    logger.addHandler(console_handler)

    # File Handler
    if log_file:
        log_file.parent.mkdir(parents=True, exist_ok=True)
        file_handler = logging.FileHandler(log_file, encoding="utf-8")
        file_handler.setFormatter(formatter)
        logger.addHandler(file_handler)

    return logger

def safe_relative_path(path: Union[str, Path], base: Path = BASE_DIR) -> str:
    """Returns path relative to base directory if possible, otherwise absolute string."""
    try:
        p = Path(path)
        return str(p.relative_to(base))
    except (ValueError, TypeError):
        return str(path)

def is_valid_image(image_path: Path) -> Tuple[bool, str, Optional[str], Optional[Tuple[int, int]]]:
    """
    Validates if a file is a valid image, an ignored non-image file, or a corrupted image.
    
    Returns:
        (is_valid, category, error_message, (width, height))
        where category is one of: "VALID", "UNSUPPORTED", "CORRUPTED", "NOT_FOUND"
    """
    if not image_path.exists():
        return False, "NOT_FOUND", "File does not exist", None

    ext = image_path.suffix.lower()
    # Check if non-image extension or hidden file (e.g. .gitkeep, .txt, .csv)
    if ext not in ALLOWED_EXTENSIONS or image_path.name.startswith("."):
        return False, "UNSUPPORTED", f"Ignored non-image file: {image_path.name}", None

    if image_path.stat().st_size == 0:
        return False, "CORRUPTED", "Empty file (0 bytes)", None

    try:
        # Stage 1: PIL header verification
        with Image.open(image_path) as img:
            img.verify()

        # Stage 2: Reopen and full pixel decoding
        with Image.open(image_path) as img:
            img.load()
            dimensions = img.size  # (width, height)
            return True, "VALID", None, dimensions
    except (UnidentifiedImageError, OSError, ValueError) as e:
        return False, "CORRUPTED", f"Corrupted image data: {str(e)}", None

def compute_md5(file_path: Path, chunk_size: int = 65536) -> str:
    """Computes MD5 hash of a file for exact duplicate detection."""
    hasher = hashlib.md5()
    with open(file_path, "rb") as f:
        for chunk in iter(lambda: f.read(chunk_size), b""):
            hasher.update(chunk)
    return hasher.hexdigest()

def ensure_directory(path: Path) -> Path:
    """Ensures a directory exists, creating parents if necessary."""
    path.mkdir(parents=True, exist_ok=True)
    return path

def denormalize_image(
    tensor: torch.Tensor,
    mean: List[float] = IMAGENET_MEAN,
    std: List[float] = IMAGENET_STD
) -> np.ndarray:
    """
    Converts a normalized PyTorch tensor [3, H, W] back to a displayable NumPy image [H, W, 3] in range [0, 255] uint8.
    """
    # Clone tensor and detach
    img_t = tensor.clone().detach().cpu()
    
    # Handle single image tensor [3, H, W]
    if img_t.ndim == 4:
        img_t = img_t.squeeze(0)
        
    mean_t = torch.tensor(mean, dtype=torch.float32).view(3, 1, 1)
    std_t = torch.tensor(std, dtype=torch.float32).view(3, 1, 1)
    
    # Un-normalize: x = z * std + mean
    img_t = img_t * std_t + mean_t
    img_t = torch.clamp(img_t, 0.0, 1.0)
    
    # Convert [3, H, W] to [H, W, 3] and scale to 255
    img_np = img_t.permute(1, 2, 0).numpy()
    img_np = (img_np * 255).round().astype(np.uint8)
    return img_np
