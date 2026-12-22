"""
Test Set Evaluation Module for ResNet50 Transfer Learning Model.
Evaluates solely on the unseen Test partition (347 images) and produces:
  - resnet50_metrics.json
  - resnet50_classification_report.csv
  - resnet50_confusion_matrix.png
  - resnet50_confusion_matrix_normalized.png
  - resnet50_test_predictions.csv
"""

import json
import argparse
from pathlib import Path
from typing import Dict, Any, List

import numpy as np
import pandas as pd
import matplotlib.pyplot as plt
import torch
import torch.nn as nn
from torch.utils.data import DataLoader
from sklearn.metrics import (
    accuracy_score,
    precision_score,
    recall_score,
    f1_score,
    classification_report,
    confusion_matrix,
)

from .config import (
    BASE_DIR,
    TEST_DATA_DIR,
    CHECKPOINTS_DIR,
    EVALUATION_REPORTS_DIR,
    CLASS_NAMES,
    CLASS_TO_IDX,
    IDX_TO_CLASS,
    NUM_CLASSES,
    get_device,
)
from .dataset import create_test_dataset
from .models.resnet50_model import ResNet50Classifier
from .utils import setup_logger, ensure_directory, safe_relative_path

logger = setup_logger("ResNet50Evaluator")


def plot_confusion_matrix(
    cm: np.ndarray,
    classes: List[str],
    output_path: Path,
    normalize: bool = False,
    title: str = "ResNet50 Confusion Matrix"
) -> Path:
    """Renders and saves confusion matrix plot."""
    if normalize:
        cm_display = cm.astype("float") / cm.sum(axis=1)[:, np.newaxis]
        fmt = ".2f"
        cm_display = np.nan_to_num(cm_display)
    else:
        cm_display = cm
        fmt = "d"

    fig, ax = plt.subplots(figsize=(7, 6))
    im = ax.imshow(cm_display, interpolation="nearest", cmap=plt.cm.Blues)
    ax.figure.colorbar(im, ax=ax, fraction=0.046, pad=0.04)

    ax.set(
        xticks=np.arange(cm.shape[1]),
        yticks=np.arange(cm.shape[0]),
        xticklabels=classes,
        yticklabels=classes,
        title=title,
        ylabel="True Class (Ground Truth)",
        xlabel="Predicted Class"
    )

    plt.setp(ax.get_xticklabels(), rotation=45, ha="right", rotation_mode="anchor")

    thresh = cm_display.max() / 2.0
    for i in range(cm.shape[0]):
        for j in range(cm.shape[1]):
            val_str = format(cm_display[i, j], fmt)
            ax.text(
                j, i, val_str,
                ha="center", va="center",
                color="white" if cm_display[i, j] > thresh else "black",
                fontsize=10, fontweight="bold"
            )

    fig.tight_layout()
    plt.savefig(output_path, dpi=300)
    plt.close(fig)
    return output_path


def evaluate_resnet50(
    checkpoint_path: Path = None,
    output_dir: Path = None,
    batch_size: int = 32
) -> Dict[str, Any]:
    """Evaluates best ResNet50 checkpoint on unseen Test split."""
    device = get_device()

    if checkpoint_path is None:
        checkpoint_path = CHECKPOINTS_DIR / "resnet50_best.pth"
    checkpoint_path = Path(checkpoint_path)

    if not checkpoint_path.exists():
        raise FileNotFoundError(f"Checkpoint not found at: {checkpoint_path}")

    if output_dir is None:
        output_dir = EVALUATION_REPORTS_DIR
    output_dir = Path(output_dir)
    ensure_directory(output_dir)

    logger.info("=" * 60)
    logger.info("STARTING RESNET50 TEST SET EVALUATION")
    logger.info("=" * 60)
    logger.info(f"Loading checkpoint: {checkpoint_path}")

    # 1. Load Model
    model = ResNet50Classifier(num_classes=NUM_CLASSES, pretrained=False).to(device)
    checkpoint = torch.load(checkpoint_path, map_location=device)
    model.load_state_dict(checkpoint["model_state_dict"])
    model.eval()

    # 2. Test DataLoader
    test_dataset = create_test_dataset()
    test_loader = DataLoader(
        test_dataset,
        batch_size=batch_size,
        shuffle=False,
        num_workers=0,
        pin_memory=False
    )
    logger.info(f"Test samples to evaluate: {len(test_dataset)} across {len(test_loader)} batches")

    # 3. Inference
    all_preds = []
    all_targets = []
    all_probs = []

    with torch.no_grad():
        for images, targets in test_loader:
            images = images.to(device)
            outputs = model(images)
            probs = torch.softmax(outputs, dim=1)
            _, preds = torch.max(probs, dim=1)

            all_preds.extend(preds.cpu().numpy().tolist())
            all_targets.extend(targets.numpy().tolist())
            all_probs.extend(probs.cpu().numpy().tolist())

    all_preds = np.array(all_preds)
    all_targets = np.array(all_targets)
    all_probs = np.array(all_probs)

    # 4. Metrics
    test_acc = accuracy_score(all_targets, all_preds)
    weighted_p = precision_score(all_targets, all_preds, average="weighted", zero_division=0)
    weighted_r = recall_score(all_targets, all_preds, average="weighted", zero_division=0)
    weighted_f1 = f1_score(all_targets, all_preds, average="weighted", zero_division=0)
    macro_p = precision_score(all_targets, all_preds, average="macro", zero_division=0)
    macro_r = recall_score(all_targets, all_preds, average="macro", zero_division=0)
    macro_f1 = f1_score(all_targets, all_preds, average="macro", zero_division=0)

    cm = confusion_matrix(all_targets, all_preds)

    # Per-Class metrics
    clf_dict = classification_report(
        all_targets,
        all_preds,
        target_names=CLASS_NAMES,
        output_dict=True,
        zero_division=0
    )

    # 5. Save Predictions CSV
    predictions_records = []
    for idx, (img_path, true_lbl) in enumerate(test_dataset.samples):
        pred_lbl = all_preds[idx]
        conf = all_probs[idx][pred_lbl]
        predictions_records.append({
            "image_path": safe_relative_path(img_path),
            "true_label_idx": int(true_lbl),
            "true_class": CLASS_NAMES[true_lbl],
            "predicted_label_idx": int(pred_lbl),
            "predicted_class": CLASS_NAMES[pred_lbl],
            "confidence": round(float(conf), 4),
            "correct": bool(true_lbl == pred_lbl)
        })

    preds_df = pd.DataFrame(predictions_records)
    preds_csv_path = output_dir / "resnet50_test_predictions.csv"
    preds_df.to_csv(preds_csv_path, index=False)
    logger.info(f"Saved test predictions: {preds_csv_path}")

    # 6. Save Classification Report CSV
    clf_df = pd.DataFrame(clf_dict).transpose()
    clf_csv_path = output_dir / "resnet50_classification_report.csv"
    clf_df.to_csv(clf_csv_path)
    logger.info(f"Saved classification report: {clf_csv_path}")

    # 7. Confusion Matrix Plots
    cm_path = output_dir / "resnet50_confusion_matrix.png"
    cm_norm_path = output_dir / "resnet50_confusion_matrix_normalized.png"
    plot_confusion_matrix(cm, CLASS_NAMES, cm_path, normalize=False, title="ResNet50 Confusion Matrix (Raw Counts)")
    plot_confusion_matrix(cm, CLASS_NAMES, cm_norm_path, normalize=True, title="ResNet50 Confusion Matrix (Normalized)")
    logger.info(f"Saved confusion matrix plots: {cm_path.name}, {cm_norm_path.name}")

    # 8. Save Metrics JSON
    metrics_summary = {
        "model_name": "ResNet50",
        "evaluated_checkpoint": checkpoint_path.name,
        "best_epoch_in_training": checkpoint.get("epoch", None),
        "test_samples_total": len(test_dataset),
        "test_accuracy": round(float(test_acc), 4),
        "weighted_metrics": {
            "precision": round(float(weighted_p), 4),
            "recall": round(float(weighted_r), 4),
            "f1_score": round(float(weighted_f1), 4)
        },
        "macro_metrics": {
            "precision": round(float(macro_p), 4),
            "recall": round(float(macro_r), 4),
            "f1_score": round(float(macro_f1), 4)
        },
        "per_class_metrics": {
            cls_name: {
                "precision": round(float(clf_dict[cls_name]["precision"]), 4),
                "recall": round(float(clf_dict[cls_name]["recall"]), 4),
                "f1_score": round(float(clf_dict[cls_name]["f1-score"]), 4),
                "support": int(clf_dict[cls_name]["support"])
            }
            for cls_name in CLASS_NAMES
        },
        "confusion_matrix": cm.tolist()
    }

    metrics_json_path = output_dir / "resnet50_metrics.json"
    with open(metrics_json_path, "w", encoding="utf-8") as f:
        json.dump(metrics_summary, f, indent=2)
    logger.info(f"Saved metrics JSON: {metrics_json_path}")

    # Log Terminal Summary
    print("\n" + "=" * 60)
    print("RESNET50 TEST EVALUATION RESULTS")
    print("=" * 60)
    print(f"Test Accuracy:       {test_acc * 100:.2f}%")
    print(f"Weighted Precision:  {weighted_p:.4f}")
    print(f"Weighted Recall:     {weighted_r:.4f}")
    print(f"Weighted F1-Score:   {weighted_f1:.4f}")
    print(f"Macro Precision:     {macro_p:.4f}")
    print(f"Macro Recall:        {macro_r:.4f}")
    print(f"Macro F1-Score:      {macro_f1:.4f}")
    print("\nPer-Class Breakdown:")
    for cls_name in CLASS_NAMES:
        c_p = clf_dict[cls_name]["precision"]
        c_r = clf_dict[cls_name]["recall"]
        c_f1 = clf_dict[cls_name]["f1-score"]
        c_sup = int(clf_dict[cls_name]["support"])
        print(f"  {cls_name:>15s} | P: {c_p:.4f} | R: {c_r:.4f} | F1: {c_f1:.4f} | Support: {c_sup}")
    print("=" * 60 + "\n")

    return metrics_summary


def main():
    parser = argparse.ArgumentParser(description="Evaluate ResNet50 on Test Set")
    parser.add_argument("--checkpoint", type=str, default=None, help="Path to resnet50_best.pth")
    parser.add_argument("--output_dir", type=str, default=None, help="Output directory")
    args = parser.parse_args()

    evaluate_resnet50(
        checkpoint_path=Path(args.checkpoint) if args.checkpoint else None,
        output_dir=Path(args.output_dir) if args.output_dir else None
    )


if __name__ == "__main__":
    main()
