"""
PyTorch Dataset Module for Sugarcane Leaf Disease Classification.
Provides ImageFolder dataset wrappers, class mapping validation, distribution analysis, and class weight computation.
"""

from pathlib import Path
from typing import Dict, Any, Optional, Tuple
from collections import Counter

import numpy as np
import torch
from torch.utils.data import Dataset
from torchvision.datasets import ImageFolder

from .config import (
    TRAIN_DATA_DIR,
    VAL_DATA_DIR,
    TEST_DATA_DIR,
    CLASS_TO_IDX,
    IDX_TO_CLASS,
    CLASS_NAMES,
    NUM_CLASSES,
    verify_class_mapping,
)
from .transforms import get_train_transforms, get_val_transforms, get_test_transforms
from .utils import setup_logger

logger = setup_logger("Dataset")


def create_dataset(
    split: str,
    root_dir: Optional[Path] = None,
    transform: Optional[Any] = None
) -> ImageFolder:
    """
    Creates a torchvision ImageFolder dataset for the specified split and verifies class mapping.
    
    Args:
        split: One of 'train', 'val' / 'validation', 'test'
        root_dir: Directory path containing class subdirectories.
        transform: Transformations to apply.
        
    Returns:
        ImageFolder dataset with validated class mapping.
    """
    split_lower = split.lower()
    if root_dir is None:
        if split_lower in ("train", "training"):
            root_dir = TRAIN_DATA_DIR
            if transform is None:
                transform = get_train_transforms()
        elif split_lower in ("val", "validation"):
            root_dir = VAL_DATA_DIR
            if transform is None:
                transform = get_val_transforms()
        elif split_lower in ("test", "testing"):
            root_dir = TEST_DATA_DIR
            if transform is None:
                transform = get_test_transforms()
        else:
            raise ValueError(f"Unknown split: {split}. Expected 'train', 'validation', or 'test'.")

    root_dir = Path(root_dir)
    if not root_dir.exists():
        raise FileNotFoundError(f"Dataset split directory not found at: {root_dir}")

    dataset = ImageFolder(root=str(root_dir), transform=transform)

    # Fail fast if class mapping does not match the centralized project mapping
    verify_class_mapping(dataset.class_to_idx)
    return dataset


def create_train_dataset(root_dir: Optional[Path] = None, transform: Optional[Any] = None) -> ImageFolder:
    """Creates the training dataset with training augmentation."""
    return create_dataset(split="train", root_dir=root_dir, transform=transform)


def create_val_dataset(root_dir: Optional[Path] = None, transform: Optional[Any] = None) -> ImageFolder:
    """Creates the validation dataset with deterministic preprocessing."""
    return create_dataset(split="validation", root_dir=root_dir, transform=transform)


def create_test_dataset(root_dir: Optional[Path] = None, transform: Optional[Any] = None) -> ImageFolder:
    """Creates the test dataset with deterministic preprocessing."""
    return create_dataset(split="test", root_dir=root_dir, transform=transform)


def get_class_distribution(dataset: ImageFolder) -> Dict[str, Any]:
    """
    Computes class counts, percentages, and imbalance ratios dynamically from an ImageFolder dataset.
    """
    targets = [target for _, target in dataset.samples]
    counter = Counter(targets)
    total_samples = len(targets)
    max_count = max(counter.values()) if counter else 1

    distribution = {}
    for folder_name, label_idx in sorted(CLASS_TO_IDX.items(), key=lambda x: x[1]):
        count = counter.get(label_idx, 0)
        percentage = round((count / total_samples) * 100, 2) if total_samples > 0 else 0.0
        ratio_to_majority = round(count / max_count, 3) if max_count > 0 else 0.0

        distribution[folder_name] = {
            "label_idx": label_idx,
            "display_name": IDX_TO_CLASS[label_idx],
            "count": count,
            "percentage": percentage,
            "ratio_to_majority": ratio_to_majority
        }

    return {
        "total_samples": total_samples,
        "classes": distribution
    }


def calculate_class_weights(dataset: ImageFolder, method: str = "inverse_frequency") -> torch.Tensor:
    """
    Calculates class weights for loss balancing (e.g. Weighted CrossEntropyLoss).
    
    Methods:
      - 'inverse_frequency' / 'balanced': w_c = N / (C * N_c) (Standard Scikit-Learn balanced formula)
      - 'max_ratio': w_c = max(N) / N_c
    
    Returns:
        torch.FloatTensor of shape (NUM_CLASSES,)
    """
    targets = [target for _, target in dataset.samples]
    counter = Counter(targets)
    total_samples = len(targets)
    num_classes = NUM_CLASSES

    weights = np.zeros(num_classes, dtype=np.float32)

    if method in ("inverse_frequency", "balanced"):
        for label_idx in range(num_classes):
            cls_count = counter.get(label_idx, 0)
            if cls_count > 0:
                weights[label_idx] = total_samples / (num_classes * cls_count)
            else:
                weights[label_idx] = 1.0
    elif method == "max_ratio":
        max_count = max(counter.values()) if counter else 1
        for label_idx in range(num_classes):
            cls_count = counter.get(label_idx, 0)
            weights[label_idx] = max_count / max(cls_count, 1)
    else:
        raise ValueError(f"Unknown class weighting method: {method}")

    # Normalize weights so that mean is 1.0
    weights = weights / weights.mean()
    return torch.tensor(weights, dtype=torch.float32)
