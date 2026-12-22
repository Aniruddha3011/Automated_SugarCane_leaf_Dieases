"""
Misclassification Analysis Module for CustomCNN Baseline.
Identifies incorrectly classified test samples and generates visual diagnostics.
Saves to reports/evaluation/misclassified_samples.png.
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

logger = setup_logger("MisclassificationAnalysis")


def analyze_misclassifications(
    predictions_csv_path: Path = None,
    output_image_path: Path = None,
    max_samples: int = 20
) -> Path:
    """
    Visualizes up to max_samples misclassified test images showing true class,
    predicted class, and confidence score.
    """
    if predictions_csv_path is None:
        predictions_csv_path = EVALUATION_REPORTS_DIR / "custom_cnn_test_predictions.csv"
    predictions_csv_path = Path(predictions_csv_path)

    if not predictions_csv_path.exists():
        raise FileNotFoundError(f"Predictions CSV not found at: {predictions_csv_path}")

    if output_image_path is None:
        output_image_path = EVALUATION_REPORTS_DIR / "misclassified_samples.png"
    output_image_path = Path(output_image_path)
    ensure_directory(output_image_path.parent)

    df = pd.read_csv(predictions_csv_path)
    wrong_df = df[df["correct"] == False].copy()

    total_wrong = len(wrong_df)
    total_test = len(df)
    logger.info(f"Total misclassifications in test set: {total_wrong} / {total_test} ({round(total_wrong/total_test*100, 2)}%)")

    if total_wrong == 0:
        logger.info("Perfect score on test set! No misclassifications to visualize.")
        return output_image_path

    # Sample up to max_samples
    samples_to_plot = wrong_df.head(max_samples)
    n_samples = len(samples_to_plot)

    # Grid layout: 4 columns
    cols = min(4, n_samples)
    rows = math.ceil(n_samples / cols)

    fig, axes = plt.subplots(rows, cols, figsize=(3.8 * cols, 4.0 * rows))
    fig.suptitle(
        f"CustomCNN Baseline — Misclassified Test Samples ({n_samples} examples)",
        fontsize=14,
        fontweight="bold",
        y=0.995
    )

    if rows == 1 and cols == 1:
        axes = [axes]
    elif rows == 1 or cols == 1:
        axes = axes.flatten()
    else:
        axes = axes.flatten()

    for i, (_, row) in enumerate(samples_to_plot.iterrows()):
        ax = axes[i]
        img_path = BASE_DIR / row["image_path"]

        try:
            with Image.open(img_path) as img:
                img_rgb = ensure_rgb(img.copy())
            ax.imshow(img_rgb)
        except Exception as e:
            ax.text(0.5, 0.5, f"Image Load Error\n{e}", ha="center", va="center")

        title_text = (
            f"True: {row['true_class']}\n"
            f"Pred: {row['predicted_class']}\n"
            f"Conf: {row['confidence']:.2%}"
        )
        ax.set_title(title_text, fontsize=9.5, fontweight="bold", color="#b30000", pad=6)
        ax.axis("off")

    # Turn off any unused subplot axes
    for j in range(n_samples, len(axes)):
        axes[j].axis("off")

    plt.tight_layout()
    plt.savefig(output_image_path, dpi=300, bbox_inches="tight")
    plt.close()

    logger.info(f"Saved misclassifications visualization to: {output_image_path}")
    return output_image_path


def main():
    parser = argparse.ArgumentParser(description="Analyze Misclassified Test Images")
    parser.add_argument("--predictions_csv", type=str, default=None, help="Path to predictions CSV")
    parser.add_argument("--output", type=str, default=None, help="Output path for plot")
    parser.add_argument("--max_samples", type=int, default=20)
    args = parser.parse_args()

    analyze_misclassifications(
        predictions_csv_path=Path(args.predictions_csv) if args.predictions_csv else None,
        output_image_path=Path(args.output) if args.output else None,
        max_samples=args.max_samples
    )


if __name__ == "__main__":
    main()
