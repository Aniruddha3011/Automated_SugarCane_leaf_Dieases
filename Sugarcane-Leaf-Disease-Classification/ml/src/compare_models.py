"""
Model Comparison and Final Selection Module.
Compares Custom CNN baseline against ResNet50 Transfer Learning model.
Generates model_comparison.csv, model_comparison.png, and saves models/final_model.json.
"""

import json
import argparse
from pathlib import Path
from typing import Dict, Any, List

import numpy as np
import pandas as pd
import matplotlib.pyplot as plt

from .config import BASE_DIR, EVALUATION_REPORTS_DIR, CHECKPOINTS_DIR, NUM_CLASSES, CLASS_NAMES
from .utils import setup_logger, ensure_directory

logger = setup_logger("ModelComparison")


def compare_and_select_model(
    custom_cnn_json: Path = None,
    resnet50_json: Path = None,
    output_dir: Path = None
) -> Dict[str, Any]:
    """Dynamically loads model metrics, generates comparison artifacts, and selects final production model."""
    if custom_cnn_json is None:
        custom_cnn_json = EVALUATION_REPORTS_DIR / "custom_cnn_metrics.json"
    if resnet50_json is None:
        resnet50_json = EVALUATION_REPORTS_DIR / "resnet50_metrics.json"

    custom_cnn_json = Path(custom_cnn_json)
    resnet50_json = Path(resnet50_json)

    if output_dir is None:
        output_dir = EVALUATION_REPORTS_DIR
    output_dir = Path(output_dir)
    ensure_directory(output_dir)

    models_dir = BASE_DIR / "models"
    ensure_directory(models_dir)

    logger.info("=" * 60)
    logger.info("STARTING MODEL COMPARISON & SELECTION")
    logger.info("=" * 60)

    # 1. Load Metrics
    with open(custom_cnn_json, "r", encoding="utf-8") as f:
        cnn_data = json.load(f)

    resnet_available = resnet50_json.exists()
    if resnet_available:
        with open(resnet50_json, "r", encoding="utf-8") as f:
            resnet_data = json.load(f)
    else:
        logger.warning(f"ResNet50 metrics not found at {resnet50_json}. Using Custom CNN as sole model.")
        resnet_data = None

    records = []

    # Custom CNN Record
    records.append({
        "model": "Custom CNN (Baseline)",
        "accuracy": round(float(cnn_data["test_accuracy"]), 4),
        "weighted_precision": round(float(cnn_data["weighted_metrics"]["precision"]), 4),
        "weighted_recall": round(float(cnn_data["weighted_metrics"]["recall"]), 4),
        "weighted_f1": round(float(cnn_data["weighted_metrics"]["f1_score"]), 4),
        "macro_precision": round(float(cnn_data["macro_metrics"]["precision"]), 4),
        "macro_recall": round(float(cnn_data["macro_metrics"]["recall"]), 4),
        "macro_f1": round(float(cnn_data["macro_metrics"]["f1_score"]), 4),
        "checkpoint": "custom_cnn_best.pth",
        "architecture_type": "Custom 4-Stage CNN"
    })

    if resnet_data:
        records.append({
            "model": "ResNet50 (Transfer Learning)",
            "accuracy": round(float(resnet_data["test_accuracy"]), 4),
            "weighted_precision": round(float(resnet_data["weighted_metrics"]["precision"]), 4),
            "weighted_recall": round(float(resnet_data["weighted_metrics"]["recall"]), 4),
            "weighted_f1": round(float(resnet_data["weighted_metrics"]["f1_score"]), 4),
            "macro_precision": round(float(resnet_data["macro_metrics"]["precision"]), 4),
            "macro_recall": round(float(resnet_data["macro_metrics"]["recall"]), 4),
            "macro_f1": round(float(resnet_data["macro_metrics"]["f1_score"]), 4),
            "checkpoint": "resnet50_best.pth",
            "architecture_type": "Pretrained ResNet50"
        })

    df = pd.DataFrame(records)
    csv_path = output_dir / "model_comparison.csv"
    df.to_csv(csv_path, index=False)
    logger.info(f"Saved model comparison table: {csv_path}")

    # 2. Decision Logic
    cnn_acc = records[0]["accuracy"]
    cnn_f1 = records[0]["weighted_f1"]

    if resnet_data:
        res_acc = records[1]["accuracy"]
        res_f1 = records[1]["weighted_f1"]

        if res_acc > cnn_acc or (res_acc == cnn_acc and res_f1 >= cnn_f1):
            selected_model_name = "ResNet50"
            selected_checkpoint = "resnet50_best.pth"
            selected_reason = (
                f"ResNet50 achieved higher test performance (Accuracy: {res_acc*100:.2f}%, Weighted F1: {res_f1:.4f}) "
                f"compared to Custom CNN (Accuracy: {cnn_acc*100:.2f}%, Weighted F1: {cnn_f1:.4f})."
            )
        else:
            selected_model_name = "CustomCNN"
            selected_checkpoint = "custom_cnn_best.pth"
            selected_reason = (
                f"Custom CNN baseline achieved higher or equal test performance (Accuracy: {cnn_acc*100:.2f}%, Weighted F1: {cnn_f1:.4f}) "
                f"with fewer parameters (1.2M vs 23.5M) compared to ResNet50 (Accuracy: {res_acc*100:.2f}%, Weighted F1: {res_f1:.4f})."
            )
    else:
        selected_model_name = "CustomCNN"
        selected_checkpoint = "custom_cnn_best.pth"
        selected_reason = f"Custom CNN baseline is verified with {cnn_acc*100:.2f}% accuracy."

    # 3. Save models/final_model.json
    final_model_config = {
        "model_name": selected_model_name,
        "checkpoint": selected_checkpoint,
        "checkpoint_path": str(CHECKPOINTS_DIR / selected_checkpoint),
        "num_classes": NUM_CLASSES,
        "class_names": CLASS_NAMES,
        "selected_reason": selected_reason,
        "benchmark_comparison": records
    }

    final_model_json_path = models_dir / "final_model.json"
    with open(final_model_json_path, "w", encoding="utf-8") as f:
        json.dump(final_model_config, f, indent=2)
    logger.info(f"Saved selected final model metadata to: {final_model_json_path}")

    # 4. Generate Visual Comparison Plot
    if resnet_data:
        metrics_to_plot = ["accuracy", "weighted_f1", "macro_f1", "weighted_precision", "weighted_recall"]
        metric_labels = ["Test Accuracy", "Weighted F1", "Macro F1", "Weighted Precision", "Weighted Recall"]

        cnn_vals = [records[0][m] * 100 for m in metrics_to_plot]
        res_vals = [records[1][m] * 100 for m in metrics_to_plot]

        x = np.arange(len(metrics_to_plot))
        width = 0.35

        fig, ax = plt.subplots(figsize=(10, 6))
        rects1 = ax.bar(x - width/2, cnn_vals, width, label="Custom CNN (Baseline)", color="#1f77b4", edgecolor="black")
        rects2 = ax.bar(x + width/2, res_vals, width, label="ResNet50 (Transfer Learning)", color="#2ca02c", edgecolor="black")

        ax.set_ylabel("Score (%)", fontsize=11, fontweight="bold")
        ax.set_title("Model Benchmark Comparison — Custom CNN vs ResNet50", fontsize=13, fontweight="bold", pad=14)
        ax.set_xticks(x)
        ax.set_xticklabels(metric_labels, fontsize=10, fontweight="bold")
        ax.set_ylim(0, 105)
        ax.legend(frameon=True, fontsize=10, loc="lower right")
        ax.grid(True, linestyle=":", alpha=0.6, axis="y")

        def autolabel(rects):
            for rect in rects:
                height = rect.get_height()
                ax.annotate(f"{height:.2f}%",
                            xy=(rect.get_x() + rect.get_width() / 2, height),
                            xytext=(0, 3),
                            textcoords="offset points",
                            ha="center", va="bottom", fontsize=9, fontweight="bold")

        autolabel(rects1)
        autolabel(rects2)

        fig.tight_layout()
        plot_path = output_dir / "model_comparison.png"
        plt.savefig(plot_path, dpi=300)
        plt.close(fig)
        logger.info(f"Saved model comparison plot: {plot_path}")

    logger.info("=" * 60)
    logger.info(f"FINAL MODEL SELECTED: {selected_model_name}")
    logger.info(f"Reason: {selected_reason}")
    logger.info("=" * 60)
    return final_model_config


def main():
    compare_and_select_model()


if __name__ == "__main__":
    main()
