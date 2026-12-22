"""
Plotting Module for CustomCNN Training Curves.
Generates Publication-Quality Loss and Accuracy Curves from training history.
Saves to reports/training/custom_cnn_loss_curve.png & custom_cnn_accuracy_curve.png.
"""

import json
import argparse
from pathlib import Path
from typing import Tuple
import matplotlib.pyplot as plt

from .config import TRAINING_REPORTS_DIR
from .utils import ensure_directory


def plot_training_curves(
    history_json_path: Path = None,
    output_dir: Path = None
) -> Tuple[Path, Path]:
    """Plots training/validation loss and accuracy curves from history JSON."""
    if history_json_path is None:
        history_json_path = TRAINING_REPORTS_DIR / "custom_cnn_history.json"
    history_json_path = Path(history_json_path)

    if not history_json_path.exists():
        raise FileNotFoundError(f"Training history file not found at: {history_json_path}")

    if output_dir is None:
        output_dir = TRAINING_REPORTS_DIR
    output_dir = Path(output_dir)
    ensure_directory(output_dir)

    with open(history_json_path, "r", encoding="utf-8") as f:
        data = json.load(f)

    history = data.get("history", data)
    train_loss = history["train_loss"]
    val_loss = history["val_loss"]
    train_acc = history["train_accuracy"]
    val_acc = history["val_accuracy"]
    epochs = list(range(1, len(train_loss) + 1))
    best_epoch = data.get("best_epoch", int(epochs[val_loss.index(min(val_loss))]))

    # 1. Loss Curve
    plt.figure(figsize=(8, 5))
    plt.plot(epochs, train_loss, label="Training Loss", color="#1f77b4", linewidth=2.2, marker="o", markersize=4)
    plt.plot(epochs, val_loss, label="Validation Loss", color="#d62728", linewidth=2.2, marker="s", markersize=4)
    plt.axvline(x=best_epoch, color="gray", linestyle="--", alpha=0.7, label=f"Best Model (Epoch {best_epoch})")
    
    plt.title("CustomCNN Baseline — Training & Validation Loss", fontsize=13, fontweight="bold", pad=12)
    plt.xlabel("Epoch", fontsize=11, fontweight="bold")
    plt.ylabel("Cross-Entropy Loss", fontsize=11, fontweight="bold")
    plt.legend(frameon=True, fontsize=10, loc="upper right")
    plt.grid(True, linestyle=":", alpha=0.6)
    plt.tight_layout()

    loss_curve_path = output_dir / "custom_cnn_loss_curve.png"
    plt.savefig(loss_curve_path, dpi=300)
    plt.close()

    # 2. Accuracy Curve
    plt.figure(figsize=(8, 5))
    plt.plot(epochs, train_acc, label="Training Accuracy", color="#2ca02c", linewidth=2.2, marker="o", markersize=4)
    plt.plot(epochs, val_acc, label="Validation Accuracy", color="#ff7f0e", linewidth=2.2, marker="s", markersize=4)
    plt.axvline(x=best_epoch, color="gray", linestyle="--", alpha=0.7, label=f"Best Model (Epoch {best_epoch})")

    plt.title("CustomCNN Baseline — Training & Validation Accuracy", fontsize=13, fontweight="bold", pad=12)
    plt.xlabel("Epoch", fontsize=11, fontweight="bold")
    plt.ylabel("Accuracy (%)", fontsize=11, fontweight="bold")
    plt.legend(frameon=True, fontsize=10, loc="lower right")
    plt.grid(True, linestyle=":", alpha=0.6)
    plt.tight_layout()

    acc_curve_path = output_dir / "custom_cnn_accuracy_curve.png"
    plt.savefig(acc_curve_path, dpi=300)
    plt.close()

    print(f"[INFO] Saved loss curve to: {loss_curve_path}")
    print(f"[INFO] Saved accuracy curve to: {acc_curve_path}")
    return loss_curve_path, acc_curve_path


def main():
    parser = argparse.ArgumentParser(description="Plot CustomCNN Training Curves")
    parser.add_argument("--history", type=str, default=None, help="Path to training history JSON")
    parser.add_argument("--output_dir", type=str, default=None, help="Output directory for plots")
    args = parser.parse_args()

    plot_training_curves(
        history_json_path=Path(args.history) if args.history else None,
        output_dir=Path(args.output_dir) if args.output_dir else None
    )


if __name__ == "__main__":
    main()
