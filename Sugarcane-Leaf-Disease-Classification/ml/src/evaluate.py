"""
Test Set Evaluation Module for CustomCNN Baseline.
Loads the best trained model checkpoint, evaluates solely on the unseen Test partition,
and produces comprehensive metrics, classification reports, confusion matrices, and predictions CSV.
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
from .models.custom_cnn import CustomCNN
from .utils import setup_logger, ensure_directory, safe_relative_path

logger = setup_logger("Evaluator")


def evaluate_test_set(
    checkpoint_path: Path = None,
    output_dir: Path = None,
    batch_size: int = 32
) -> Dict[str, Any]:
    """
    Evaluates the best model checkpoint on the test partition and saves all reports.
    """
    if checkpoint_path is None:
        checkpoint_path = CHECKPOINTS_DIR / "custom_cnn_best.pth"
    checkpoint_path = Path(checkpoint_path)

    if not checkpoint_path.exists():
        raise FileNotFoundError(f"Checkpoint not found at: {checkpoint_path}")

    if output_dir is None:
        output_dir = EVALUATION_REPORTS_DIR
    output_dir = Path(output_dir)
    ensure_directory(output_dir)

    device = get_device()
    logger.info("=" * 60)
    logger.info("STARTING CUSTOM CNN TEST SET EVALUATION")
    logger.info("=" * 60)
    logger.info(f"Loading checkpoint: {checkpoint_path.resolve()}")
    logger.info(f"Evaluation Device: {device}")

    # 1. Load Model from Checkpoint
    checkpoint = torch.load(checkpoint_path, map_location=device)
    model = CustomCNN(num_classes=NUM_CLASSES).to(device)
    model.load_state_dict(checkpoint["model_state_dict"])
    model.eval()

    # 2. Create Test DataLoader
    test_dataset = create_test_dataset()
    test_loader = DataLoader(
        test_dataset,
        batch_size=batch_size,
        shuffle=False,
        num_workers=0
    )
    logger.info(f"Test samples to evaluate: {len(test_dataset)} across {len(test_loader)} batches")

    # 3. Collect Predictions & Confidences
    all_targets = []
    all_preds = []
    all_confs = []
    sample_records = []

    softmax = nn.Softmax(dim=1)
    sample_idx = 0

    with torch.no_grad():
        for images, targets in test_loader:
            images = images.to(device)
            outputs = model(images)
            probs = softmax(outputs)
            confs, preds = torch.max(probs, dim=1)

            targets_np = targets.cpu().numpy()
            preds_np = preds.cpu().numpy()
            confs_np = confs.cpu().numpy()

            all_targets.extend(targets_np)
            all_preds.extend(preds_np)
            all_confs.extend(confs_np)

            for i in range(len(targets_np)):
                img_file_path, _ = test_dataset.samples[sample_idx]
                true_cls_name = IDX_TO_CLASS[targets_np[i]]
                pred_cls_name = IDX_TO_CLASS[preds_np[i]]
                is_correct = bool(targets_np[i] == preds_np[i])

                sample_records.append({
                    "image_path": safe_relative_path(Path(img_file_path)),
                    "true_class": true_cls_name,
                    "true_label": int(targets_np[i]),
                    "predicted_class": pred_cls_name,
                    "predicted_label": int(preds_np[i]),
                    "confidence": round(float(confs_np[i]), 4),
                    "correct": is_correct
                })
                sample_idx += 1

    all_targets = np.array(all_targets)
    all_preds = np.array(all_preds)

    # 4. Compute Metrics
    test_acc = accuracy_score(all_targets, all_preds)
    prec_weighted = precision_score(all_targets, all_preds, average="weighted", zero_division=0)
    rec_weighted = recall_score(all_targets, all_preds, average="weighted", zero_division=0)
    f1_weighted = f1_score(all_targets, all_preds, average="weighted", zero_division=0)

    prec_macro = precision_score(all_targets, all_preds, average="macro", zero_division=0)
    rec_macro = recall_score(all_targets, all_preds, average="macro", zero_division=0)
    f1_macro = f1_score(all_targets, all_preds, average="macro", zero_division=0)

    # Per-Class Classification Report
    clf_report_dict = classification_report(
        all_targets,
        all_preds,
        target_names=CLASS_NAMES,
        output_dict=True,
        zero_division=0
    )

    # 5. Save Test Predictions CSV
    pred_df = pd.DataFrame(sample_records)
    pred_csv_path = output_dir / "custom_cnn_test_predictions.csv"
    pred_df.to_csv(pred_csv_path, index=False)
    logger.info(f"Saved test predictions to: {pred_csv_path}")

    # 6. Save Classification Report CSV
    report_rows = []
    for cls_name in CLASS_NAMES:
        row = clf_report_dict.get(cls_name, {})
        report_rows.append({
            "Class": cls_name,
            "Precision": round(row.get("precision", 0.0), 4),
            "Recall": round(row.get("recall", 0.0), 4),
            "F1-Score": round(row.get("f1-score", 0.0), 4),
            "Support": int(row.get("support", 0))
        })
    clf_df = pd.DataFrame(report_rows)
    clf_csv_path = output_dir / "custom_cnn_classification_report.csv"
    clf_df.to_csv(clf_csv_path, index=False)
    logger.info(f"Saved classification report to: {clf_csv_path}")

    # 7. Compute & Save Confusion Matrices
    cm = confusion_matrix(all_targets, all_preds, labels=list(range(NUM_CLASSES)))
    cm_norm = cm.astype("float") / cm.sum(axis=1)[:, np.newaxis]
    cm_norm = np.nan_to_num(cm_norm)

    _plot_confusion_matrix(
        cm,
        class_names=CLASS_NAMES,
        output_path=output_dir / "custom_cnn_confusion_matrix.png",
        title="CustomCNN Confusion Matrix (Raw Counts)",
        fmt="d",
        cmap="Blues"
    )

    _plot_confusion_matrix(
        cm_norm,
        class_names=CLASS_NAMES,
        output_path=output_dir / "custom_cnn_confusion_matrix_normalized.png",
        title="CustomCNN Confusion Matrix (Normalized)",
        fmt=".2f",
        cmap="Blues"
    )

    # 8. Save Metrics JSON
    metrics_summary = {
        "model_name": "CustomCNN",
        "evaluated_checkpoint": str(checkpoint_path.name),
        "best_epoch_in_training": checkpoint.get("epoch"),
        "test_samples_total": len(all_targets),
        "test_accuracy": round(float(test_acc), 4),
        "weighted_metrics": {
            "precision": round(float(prec_weighted), 4),
            "recall": round(float(rec_weighted), 4),
            "f1_score": round(float(f1_weighted), 4)
        },
        "macro_metrics": {
            "precision": round(float(prec_macro), 4),
            "recall": round(float(rec_macro), 4),
            "f1_score": round(float(f1_macro), 4)
        },
        "per_class_metrics": {
            cls: {
                "precision": round(float(clf_report_dict[cls]["precision"]), 4),
                "recall": round(float(clf_report_dict[cls]["recall"]), 4),
                "f1_score": round(float(clf_report_dict[cls]["f1-score"]), 4),
                "support": int(clf_report_dict[cls]["support"])
            }
            for cls in CLASS_NAMES
        },
        "confusion_matrix": cm.tolist()
    }

    metrics_json_path = output_dir / "custom_cnn_metrics.json"
    with open(metrics_json_path, "w", encoding="utf-8") as f:
        json.dump(metrics_summary, f, indent=2)
    logger.info(f"Saved metrics JSON to: {metrics_json_path}")

    # 9. Console Print Summary
    print("\n" + "=" * 60)
    print("CUSTOM CNN TEST EVALUATION RESULTS")
    print("=" * 60)
    print(f"Test Accuracy:       {test_acc * 100:.2f}%")
    print(f"Weighted Precision:  {prec_weighted:.4f}")
    print(f"Weighted Recall:     {rec_weighted:.4f}")
    print(f"Weighted F1-Score:   {f1_weighted:.4f}")
    print(f"Macro Precision:     {prec_macro:.4f}")
    print(f"Macro Recall:        {rec_macro:.4f}")
    print(f"Macro F1-Score:      {f1_macro:.4f}")
    print("\nPer-Class Breakdown:")
    print(clf_df.to_string(index=False))
    print("=" * 60 + "\n")

    return metrics_summary


def _plot_confusion_matrix(
    cm: np.ndarray,
    class_names: List[str],
    output_path: Path,
    title: str,
    fmt: str = "d",
    cmap: str = "Blues"
):
    """Plots and saves confusion matrix using matplotlib without external dependencies."""
    fig, ax = plt.subplots(figsize=(7, 6))
    im = ax.imshow(cm, interpolation="nearest", cmap=cmap)
    ax.figure.colorbar(im, ax=ax, fraction=0.046, pad=0.04)

    ax.set(
        xticks=np.arange(cm.shape[1]),
        yticks=np.arange(cm.shape[0]),
        xticklabels=class_names,
        yticklabels=class_names,
        title=title,
        ylabel="Actual True Class",
        xlabel="Predicted Class"
    )
    plt.setp(ax.get_xticklabels(), rotation=30, ha="right", rotation_mode="anchor")

    thresh = cm.max() / 2.0
    for i in range(cm.shape[0]):
        for j in range(cm.shape[1]):
            val = format(cm[i, j], fmt)
            color = "white" if cm[i, j] > thresh else "black"
            ax.text(j, i, val, ha="center", va="center", color=color, fontweight="bold", fontsize=10)

    fig.tight_layout()
    plt.savefig(output_path, dpi=300)
    plt.close()
    logger.info(f"Saved confusion matrix plot to: {output_path}")


def main():
    parser = argparse.ArgumentParser(description="Evaluate CustomCNN on Test Partition")
    parser.add_argument("--checkpoint", type=str, default=None, help="Path to model checkpoint")
    parser.add_argument("--output_dir", type=str, default=None, help="Output directory for reports")
    parser.add_argument("--batch_size", type=int, default=32)
    args = parser.parse_args()

    evaluate_test_set(
        checkpoint_path=Path(args.checkpoint) if args.checkpoint else None,
        output_dir=Path(args.output_dir) if args.output_dir else None,
        batch_size=args.batch_size
    )


if __name__ == "__main__":
    main()
