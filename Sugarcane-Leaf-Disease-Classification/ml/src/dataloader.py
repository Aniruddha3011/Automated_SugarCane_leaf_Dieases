"""
PyTorch DataLoader Module for Sugarcane Leaf Disease Classification.
Provides configurable, reproducible DataLoaders for Training, Validation, and Testing sets.
"""

from typing import Tuple, Optional, Any
import torch
from torch.utils.data import DataLoader

from .config import (
    BATCH_SIZE,
    NUM_WORKERS,
    PIN_MEMORY,
    RANDOM_SEED,
    set_seed,
    get_device,
    IMAGE_HEIGHT,
)
from .dataset import (
    create_train_dataset,
    create_val_dataset,
    create_test_dataset,
    get_class_distribution,
)
from .utils import setup_logger

logger = setup_logger("DataLoader")


def create_dataloaders(
    batch_size: int = BATCH_SIZE,
    num_workers: int = NUM_WORKERS,
    pin_memory: Optional[bool] = None,
    train_transform: Optional[Any] = None,
    val_transform: Optional[Any] = None,
    test_transform: Optional[Any] = None,
    seed: int = RANDOM_SEED
) -> Tuple[DataLoader, DataLoader, DataLoader]:
    """
    Creates and returns PyTorch DataLoaders for train, validation, and test datasets.
    
    Args:
        batch_size: Number of samples per batch (default 32)
        num_workers: Number of subprocesses for data loading (default 0 on Windows)
        pin_memory: If True, copies Tensors to CUDA pinned memory before returning them.
        train_transform: Custom training transforms.
        val_transform: Custom validation transforms.
        test_transform: Custom test transforms.
        seed: Random seed for reproducibility.
        
    Returns:
        (train_loader, val_loader, test_loader)
    """
    # Enforce reproducibility
    set_seed(seed)

    # Determine safe pin_memory setting
    if pin_memory is None:
        pin_memory = PIN_MEMORY and torch.cuda.is_available()
    else:
        pin_memory = pin_memory and torch.cuda.is_available()

    # Generator for reproducible worker seeds if num_workers > 0
    generator = torch.Generator()
    generator.manual_seed(seed)

    # 1. Create datasets
    train_dataset = create_train_dataset(transform=train_transform)
    val_dataset = create_val_dataset(transform=val_transform)
    test_dataset = create_test_dataset(transform=test_transform)

    # 2. Build DataLoaders
    train_loader = DataLoader(
        train_dataset,
        batch_size=batch_size,
        shuffle=True,
        num_workers=num_workers,
        pin_memory=pin_memory,
        generator=generator,
        drop_last=False
    )

    val_loader = DataLoader(
        val_dataset,
        batch_size=batch_size,
        shuffle=False,
        num_workers=num_workers,
        pin_memory=pin_memory,
        drop_last=False
    )

    test_loader = DataLoader(
        test_dataset,
        batch_size=batch_size,
        shuffle=False,
        num_workers=num_workers,
        pin_memory=pin_memory,
        drop_last=False
    )

    return train_loader, val_loader, test_loader


def log_pipeline_summary(
    train_loader: DataLoader,
    val_loader: DataLoader,
    test_loader: DataLoader
) -> None:
    """Logs complete summary statistics of the data pipeline."""
    device = get_device()
    train_ds = train_loader.dataset
    val_ds = val_loader.dataset
    test_ds = test_loader.dataset

    dist_info = get_class_distribution(train_ds)

    logger.info(f"Using device: {device}")
    logger.info(f"Train samples: {len(train_ds)} ({len(train_loader)} batches)")
    logger.info(f"Validation samples: {len(val_ds)} ({len(val_loader)} batches)")
    logger.info(f"Test samples: {len(test_ds)} ({len(test_loader)} batches)")
    logger.info(f"Number of classes: {len(dist_info['classes'])}")
    logger.info(f"Image size: {IMAGE_HEIGHT}x{IMAGE_HEIGHT}")
    logger.info(f"Batch size: {train_loader.batch_size}")
    logger.info(f"Class mapping verified: {train_ds.class_to_idx}")
    
    logger.info("Training Class Distribution:")
    for folder, info in dist_info["classes"].items():
        logger.info(f"  - {info['display_name']} ({folder}): {info['count']} samples ({info['percentage']}%, ratio: {info['ratio_to_majority']})")
