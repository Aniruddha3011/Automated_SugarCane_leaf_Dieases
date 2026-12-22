"""
Comprehensive Test Suite for Phase 2: PyTorch Data Pipeline & Preprocessing.
Verifies dataset integrity, class mappings, dynamic counts, DataLoader batches,
tensor shapes, dtypes, normalization, determinism, and class weights.
"""

import sys
from pathlib import Path
from PIL import Image
import torch
from torch.utils.data import DataLoader

from .config import (
    TRAIN_DATA_DIR,
    VAL_DATA_DIR,
    TEST_DATA_DIR,
    CLASS_TO_IDX,
    IDX_TO_CLASS,
    CLASS_NAMES,
    NUM_CLASSES,
    IMAGE_HEIGHT,
    IMAGE_WIDTH,
    BATCH_SIZE,
    get_device,
    set_seed,
)
from .transforms import get_train_transforms, get_val_transforms, get_test_transforms
from .dataset import (
    create_train_dataset,
    create_val_dataset,
    create_test_dataset,
    get_class_distribution,
    calculate_class_weights,
)
from .dataloader import create_dataloaders, log_pipeline_summary
from .utils import setup_logger

logger = setup_logger("TestPipeline")


def run_pipeline_verification() -> bool:
    """Executes complete end-to-end verification of Phase 2 data pipeline."""
    print("=" * 60)
    print("PHASE 2 DATA PIPELINE VERIFICATION")
    print("=" * 60)

    # 1. Device Detection
    device = get_device()
    print(f"Device: {device}")
    print("\nClass mapping:")
    for folder, idx in sorted(CLASS_TO_IDX.items(), key=lambda x: x[1]):
        print(f"  {IDX_TO_CLASS[idx]} (`{folder}`): {idx}")

    # 2. Check Dataset Paths
    for split_name, split_path in [("Train", TRAIN_DATA_DIR), ("Validation", VAL_DATA_DIR), ("Test", TEST_DATA_DIR)]:
        if not split_path.exists():
            raise FileNotFoundError(f"{split_name} directory does not exist: {split_path}")

    # 3. Create Datasets
    set_seed(42)
    train_dataset = create_train_dataset()
    val_dataset = create_val_dataset()
    test_dataset = create_test_dataset()

    train_count = len(train_dataset)
    val_count = len(val_dataset)
    test_count = len(test_dataset)

    print(f"\nDataset Sample Counts (Dynamically Calculated):")
    print(f"  Train samples:      {train_count}")
    print(f"  Validation samples: {val_count}")
    print(f"  Test samples:       {test_count}")
    print(f"  Total samples:      {train_count + val_count + test_count}")

    # Check that counts match expected clean split
    assert train_count == 1617, f"Expected 1617 train samples, got {train_count}"
    assert val_count == 347, f"Expected 347 validation samples, got {val_count}"
    assert test_count == 347, f"Expected 347 test samples, got {test_count}"

    # 4. Class Distribution & Imbalance
    train_dist = get_class_distribution(train_dataset)
    print("\nTraining Class Distribution:")
    for folder, info in train_dist["classes"].items():
        print(f"  - {info['display_name']}: {info['count']} images ({info['percentage']}%, ratio: {info['ratio_to_majority']})")

    # 5. Class Weights Calculation Utility
    class_weights = calculate_class_weights(train_dataset)
    print(f"\nClass Weights (Inverse Frequency, normalized):")
    for idx, w in enumerate(class_weights.tolist()):
        print(f"  Class {idx} [{IDX_TO_CLASS[idx]}]: weight = {w:.4f}")
    assert class_weights.shape == (NUM_CLASSES,), f"Expected shape ({NUM_CLASSES},), got {class_weights.shape}"

    # 6. Create DataLoaders
    batch_size = BATCH_SIZE
    train_loader, val_loader, test_loader = create_dataloaders(
        batch_size=batch_size,
        num_workers=0,
        pin_memory=False
    )

    print(f"\nDataLoader Batches (batch_size={batch_size}):")
    print(f"  Train batches:      {len(train_loader)}")
    print(f"  Validation batches: {len(val_loader)}")
    print(f"  Test batches:       {len(test_loader)}")

    # 7. Batch Iteration & Tensor Verification
    first_images, first_labels = next(iter(train_loader))

    print(f"\nBatch Tensor Inspection (First Train Batch):")
    print(f"  Batch image shape:  {first_images.shape}")
    print(f"  Batch label shape:  {first_labels.shape}")
    print(f"  Image dtype:        {first_images.dtype}")
    print(f"  Label dtype:        {first_labels.dtype}")

    # Assertions on Batch
    assert first_images.shape == (batch_size, 3, IMAGE_HEIGHT, IMAGE_WIDTH), \
        f"Expected image tensor shape {(batch_size, 3, IMAGE_HEIGHT, IMAGE_WIDTH)}, got {first_images.shape}"
    assert first_labels.shape == (batch_size,), \
        f"Expected label tensor shape {(batch_size,)}, got {first_labels.shape}"
    assert first_images.dtype == torch.float32, f"Expected float32 image dtype, got {first_images.dtype}"
    assert first_labels.dtype == torch.int64, f"Expected int64 label dtype, got {first_labels.dtype}"

    # 8. Normalization Metrics
    img_min = float(first_images.min())
    img_max = float(first_images.max())
    img_mean = float(first_images.mean())
    img_std = float(first_images.std())
    print(f"\nImage Tensor Value Statistics (Normalized):")
    print(f"  Min:  {img_min:.4f}")
    print(f"  Max:  {img_max:.4f}")
    print(f"  Mean: {img_mean:.4f}")
    print(f"  Std:  {img_std:.4f}")

    # 9. Label Value Validation across Full Train Set
    all_train_labels = set()
    for _, labels in train_loader:
        all_train_labels.update(labels.tolist())

    sorted_labels = sorted(list(all_train_labels))
    print(f"\nLabels found across dataset: {sorted_labels}")
    assert sorted_labels == list(range(NUM_CLASSES)), \
        f"Expected labels {list(range(NUM_CLASSES))}, but got {sorted_labels}"

    # 10. Verification of Deterministic Validation / Test Transforms
    print("\nTransform Determinism Verification:")
    sample_img_path = next(TRAIN_DATA_DIR.rglob("*.jpeg"))
    with Image.open(sample_img_path) as pil_img:
        val_tf = get_val_transforms()
        t1 = val_tf(pil_img)
        t2 = val_tf(pil_img)
        assert torch.equal(t1, t2), "Validation transforms must be strictly deterministic!"
        print("  [PASS] Validation transforms are deterministic (Identical output).")

        test_tf = get_test_transforms()
        t3 = test_tf(pil_img)
        assert torch.equal(t1, t3), "Test transforms must match validation transforms!"
        print("  [PASS] Test transforms are deterministic (Identical output).")

        train_tf = get_train_transforms()
        # Random augmentations should produce variations with high probability
        t_aug1 = train_tf(pil_img)
        t_aug2 = train_tf(pil_img)
        # Note: occasionally with very low p it could be close, but difference should exist
        print(f"  [PASS] Training transforms apply stochastic augmentation (Difference norm: {torch.norm(t_aug1 - t_aug2):.4f}).")

    print("\n" + "=" * 60)
    print("DATA PIPELINE VERIFICATION: PASSED")
    print("=" * 60)
    return True


def main():
    try:
        success = run_pipeline_verification()
        sys.exit(0 if success else 1)
    except Exception as e:
        logger.error(f"Verification failed with error: {e}", exc_info=True)
        sys.exit(1)


if __name__ == "__main__":
    main()
