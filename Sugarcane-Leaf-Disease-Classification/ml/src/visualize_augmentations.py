"""
Data Augmentation Visualization Module for Sugarcane Leaf Disease Classification.
Generates visual comparisons between original training images and multiple stochastic augmentations.
Saves results to reports/preprocessing/augmentation_examples.png.
"""

import argparse
from pathlib import Path
from PIL import Image
import matplotlib.pyplot as plt
import numpy as np

from .config import (
    TRAIN_DATA_DIR,
    PREPROCESSING_REPORTS_DIR,
    CLASS_TO_IDX,
    IDX_TO_CLASS,
    CLASS_NAMES,
    set_seed,
)
from .transforms import get_train_transforms, ensure_rgb
from .utils import denormalize_image, ensure_directory, setup_logger

logger = setup_logger("VisualizeAugmentations")


def generate_augmentation_grid(
    train_dir: Path = TRAIN_DATA_DIR,
    output_path: Path = None,
    num_augmentations: int = 4,
    seed: int = 42
) -> Path:
    """
    Selects one representative image per disease class from the train set and
    generates a side-by-side grid of Original vs multiple stochastic augmentations.
    """
    set_seed(seed)
    train_dir = Path(train_dir)
    if not train_dir.exists():
        raise FileNotFoundError(f"Training directory not found: {train_dir}")

    if output_path is None:
        ensure_directory(PREPROCESSING_REPORTS_DIR)
        output_path = PREPROCESSING_REPORTS_DIR / "augmentation_examples.png"
    else:
        output_path = Path(output_path)
        ensure_directory(output_path.parent)

    train_transform = get_train_transforms()

    # Collect 1 sample image per class
    samples = []
    for folder_name, label_idx in sorted(CLASS_TO_IDX.items(), key=lambda x: x[1]):
        class_folder = train_dir / folder_name
        if not class_folder.exists():
            continue
        image_files = sorted(list(class_folder.glob("*.jpeg")) + list(class_folder.glob("*.jpg")) + list(class_folder.glob("*.png")))
        if image_files:
            # Pick a deterministic representative image
            selected_file = image_files[0]
            samples.append((folder_name, IDX_TO_CLASS[label_idx], selected_file))

    if not samples:
        raise RuntimeError("No training images found to visualize augmentations.")

    num_classes = len(samples)
    total_cols = 1 + num_augmentations  # Original + N augmentations

    fig, axes = plt.subplots(num_classes, total_cols, figsize=(3.5 * total_cols, 3.2 * num_classes))
    fig.suptitle("Data Augmentation Pipeline — Training Samples vs Stochastic Transformations", fontsize=16, fontweight="bold", y=0.995)

    if num_classes == 1:
        axes = np.expand_dims(axes, 0)

    for row_idx, (folder_name, display_name, img_path) in enumerate(samples):
        # Load raw original PIL image
        with Image.open(img_path) as raw_img:
            raw_rgb = ensure_rgb(raw_img.copy())

        # 1. Original Image Column
        ax_orig = axes[row_idx, 0]
        ax_orig.imshow(raw_rgb)
        ax_orig.set_title(f"Original\n[{display_name}]", fontsize=11, fontweight="bold")
        ax_orig.axis("off")

        # 2. Stochastic Augmented Columns
        for aug_idx in range(num_augmentations):
            col_idx = 1 + aug_idx
            ax_aug = axes[row_idx, col_idx]

            # Apply training augmentation pipeline
            augmented_tensor = train_transform(raw_rgb)

            # Denormalize tensor back to RGB image for visualization
            aug_display_np = denormalize_image(augmented_tensor)

            ax_aug.imshow(aug_display_np)
            ax_aug.set_title(f"Augmented #{aug_idx + 1}", fontsize=11)
            ax_aug.axis("off")

    plt.tight_layout()
    plt.savefig(output_path, dpi=300, bbox_inches="tight")
    plt.close()

    logger.info(f"Saved augmentation visualization to: {output_path.resolve()}")
    return output_path


def main():
    parser = argparse.ArgumentParser(description="Visualize Training Data Augmentation")
    parser.add_argument("--train_dir", type=str, default=str(TRAIN_DATA_DIR), help="Path to train directory")
    parser.add_argument("--output", type=str, default=None, help="Output path for saved image")
    parser.add_argument("--num_augs", type=int, default=4, help="Number of augmentations per image")
    args = parser.parse_args()

    generate_augmentation_grid(
        train_dir=Path(args.train_dir),
        output_path=Path(args.output) if args.output else None,
        num_augmentations=args.num_augs
    )


if __name__ == "__main__":
    main()
