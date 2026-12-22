"""
Plotting Module for ResNet50 Training History Curves.
Distinguishes Stage 1 (Feature Extraction) and Stage 2 (Fine-Tuning).
"""

import json
import argparse
from pathlib import Path
from typing import Tuple
import matplotlib.pyplot as plt

from .config import TRAINING_REPORTS_DIR
from .utils import ensure_directory


def plot_resnet50_curves(
    history_json_path: Path = None,
    output_dir: Path = None
) -> Tuple[Path, Path]:
    """Generates loss and accuracy plots for ResNet50 training."""
    if history_json_path is None:
        history_json_path = TRAINING_REPORTS_DIR / "resnet50_history.json"
    history_json_path = Path(history_json_path)

    if not history_json_path.exists():
        raise FileNotFoundError(f"ResNet50 history file not found at: {history_json_path}")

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
    stages = history.get("stage", [1] * len(train_loss))
    epochs = list(range(1, len(train_loss) + 1))
    best_epoch = data.get("best_epoch", int(epochs[val_loss.index(min(val_loss))]))
    stage1_end = data.get("stage1_epochs", 3)

    # 1. Loss Plot
    plt.figure(figsize=(9, 5))
    plt.plot(epochs, train_loss, label="Training Loss", color="#1f77b4", linewidth=2.2, marker="o", markersize=4)
    plt.plot(epochs, val_loss, label="Validation Loss", color="#d62728", linewidth=2.2, marker="s", markersize=4)
    
    if len(epochs) > stage1_end:
        plt.axvline(x=stage1_end + 0.5, color="#9467bd", linestyle=":", linewidth=1.8, label=f"Stage 2 Start (Fine-Tuning)")
    plt.axvline(x=best_epoch, color="gray", linestyle="--", alpha=0.7, label=f"Best Checkpoint (Epoch {best_epoch})")

    plt.title("ResNet50 Transfer Learning — Training & Validation Loss", fontsize=13, fontweight="bold", pad=12)
    plt.xlabel("Epoch", fontsize=11, fontweight="bold")
    plt.ylabel("Cross-Entropy Loss", fontsize=11, fontweight="bold")
    plt.legend(frameon=True, fontsize=9.5, loc="upper right")
    plt.grid(True, linestyle=":", alpha=0.6)
    plt.tight_layout()

    loss_curve_path = output_dir / "resnet50_loss_curve.png"
    plt.savefig(loss_curve_path, dpi=300)
    plt.close()

    # 2. Accuracy Plot
    plt.figure(figsize=(9, 5))
    plt.plot(epochs, train_acc, label="Training Accuracy", color="#2ca02c", linewidth=2.2, marker="o", markersize=4)
    plt.plot(epochs, val_acc, label="Validation Accuracy", color="#ff7f0e", linewidth=2.2, marker="s", markersize=4)

    if len(epochs) > stage1_end:
        plt.axvline(x=stage1_end + 0.5, color="#9467bd", linestyle=":", linewidth=1.8, label=f"Stage 2 Start (Fine-Tuning)")
    plt.axvline(x=best_epoch, color="gray", linestyle="--", alpha=0.7, label=f"Best Checkpoint (Epoch {best_epoch})")

    plt.title("ResNet50 Transfer Learning — Training & Validation Accuracy", fontsize=13, fontweight="bold", pad=12)
    plt.xlabel("Epoch", fontsize=11, fontweight="bold")
    plt.ylabel("Accuracy (%)", fontsize=11, fontweight="bold")
    plt.legend(frameon=True, fontsize=9.5, loc="lower right")
    plt.grid(True, linestyle=":", alpha=0.6)
    plt.tight_layout()

    acc_curve_path = output_dir / "resnet50_accuracy_curve.png"
    plt.savefig(acc_curve_path, dpi=300)
    plt.close()

    print(f"[INFO] Saved ResNet50 loss curve: {loss_curve_path}")
    print(f"[INFO] Saved ResNet50 accuracy curve: {acc_curve_path}")
    return loss_curve_path, acc_curve_path


def main():
    parser = argparse.ArgumentParser(description="Plot ResNet50 Training Curves")
    parser.add_argument("--history", type=str, default=None, help="Path to resnet50_history.json")
    parser.add_argument("--output_dir", type=str, default=None, help="Output directory")
    args = parser.parse_args()

    plot_resnet50_curves(
        history_json_path=Path(args.history) if args.history else None,
        output_dir=Path(args.output_dir) if args.output_dir else None
    )


if __name__ == "__main__":
    main()
