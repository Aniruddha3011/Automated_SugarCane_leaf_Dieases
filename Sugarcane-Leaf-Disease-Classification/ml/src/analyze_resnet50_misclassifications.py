"""
Misclassification Analysis Module for ResNet50 Transfer Learning Model.
Visualizes misclassified test samples with True Class, Predicted Class, and Confidence.
"""

import math
import argparse
from pathlib import Path
from PIL import Image
import matplotlib.pyplot as plt
import pandas as pd

from .config import BASE_DIR, EVALUATION_REPORTS_DIR
from .transforms import ensure_rgb
from .utils import setup_logger, ensure_directory

logger = setup_logger("ResNet50Misclassification")


def analyze_resnet50_misclassifications(
    predictions_csv_path: Path = None,
    output_image_path: Path = None,
    max_samples: int = 20
) -> Path:
    """Visualizes misclassified test samples from predictions CSV."""
    if predictions_csv_path is None:
        predictions_csv_path = EVALUATION_REPORTS_DIR / "resnet50_test_predictions.csv"
    predictions_csv_path = Path(predictions_csv_path)

    if not predictions_csv_path.exists():
        raise FileNotFoundError(f"Predictions CSV not found: {predictions_csv_path}")

    if output_image_path is None:
        output_image_path = EVALUATION_REPORTS_DIR / "resnet50_misclassified_samples.png"
    output_image_path = Path(output_image_path)
    ensure_directory(output_image_path.parent)

    df = pd.read_csv(predictions_csv_path)
    misclassified_df = df[df["correct"] == False].reset_index(drop=True)
    num_mis = len(misclassified_df)
    logger.info(f"Total misclassifications in test set: {num_mis} / {len(df)} ({round(num_mis/len(df)*100, 1)}%)")

    if num_mis == 0:
        logger.info("Perfect score! No misclassifications to visualize.")
        return output_image_path

    display_count = min(num_mis, max_samples)
    cols = 4
    rows = math.ceil(display_count / cols)

    fig, axes = plt.subplots(rows, cols, figsize=(16, 4 * rows))
    axes = axes.flatten() if rows * cols > 1 else [axes]

    for i in range(rows * cols):
        ax = axes[i]
        if i < display_count:
            row = misclassified_df.iloc[i]
            img_rel_path = row["image_path"]
            img_full_path = BASE_DIR / img_rel_path

            try:
                img = Image.open(img_full_path)
                img = ensure_rgb(img)
                ax.imshow(img)
            except Exception as e:
                ax.text(0.5, 0.5, f"Image Load Error\n{e}", ha="center", va="center")

            title_text = (
                f"True: {row['true_class']}\n"
                f"Pred: {row['predicted_class']} ({row['confidence']*100:.1f}%)"
            )
            ax.set_title(title_text, fontsize=9.5, fontweight="bold", color="darkred")
            ax.axis("off")
        else:
            ax.axis("off")

    plt.suptitle(
        f"ResNet50 Misclassified Test Samples ({display_count} of {num_mis} Errors Shown)",
        fontsize=14,
        fontweight="bold",
        y=1.00
    )
    plt.tight_layout()
    plt.savefig(output_image_path, dpi=300, bbox_inches="tight")
    plt.close(fig)

    logger.info(f"Saved misclassifications visualization to: {output_image_path}")
    return output_image_path


def main():
    parser = argparse.ArgumentParser(description="Analyze ResNet50 Misclassifications")
    parser.add_argument("--predictions", type=str, default=None, help="Path to test predictions CSV")
    parser.add_argument("--output", type=str, default=None, help="Output image path")
    parser.add_argument("--max_samples", type=int, default=20, help="Max samples to plot")
    args = parser.parse_args()

    analyze_resnet50_misclassifications(
        predictions_csv_path=Path(args.predictions) if args.predictions else None,
        output_image_path=Path(args.output) if args.output else None,
        max_samples=args.max_samples
    )


if __name__ == "__main__":
    main()
