"""
Comprehensive Dataset Analysis Module for Sugarcane Leaf Disease Classification.
Analyzes image integrity, class distribution, image dimensions, duplicates, and generates reports.
Supports 5 classes: Healthy, Mosaic, Red Rot, Rust, Yellow Disease.
"""

import json
import argparse
from pathlib import Path
from collections import defaultdict
from typing import Dict, List, Any

import numpy as np
import pandas as pd
import matplotlib.pyplot as plt
import seaborn as sns
from PIL import Image

try:
    import imagehash
    HAS_IMAGEHASH = True
except ImportError:
    HAS_IMAGEHASH = False

from .config import (
    BASE_DIR,
    RAW_DATA_DIR,
    REPORTS_DIR,
    FOLDER_TO_IDX,
    CLASS_NAMES,
    IDX_TO_CLASS,
    verify_class_mapping,
    load_yaml_config,
)
from .utils import is_valid_image, compute_md5, setup_logger, ensure_directory, safe_relative_path

logger = setup_logger("DatasetAnalysis")


class DatasetAnalyzer:
    """Analyzes agricultural image datasets for quality, balance, duplicates, and dimensions."""

    def __init__(self, data_dir: Path = RAW_DATA_DIR, output_dir: Path = None):
        self.data_dir = Path(data_dir)
        self.output_dir = Path(output_dir) if output_dir else REPORTS_DIR / "dataset_analysis"
        ensure_directory(self.output_dir)
        
        # Verify and record expected 5 classes
        verify_class_mapping(FOLDER_TO_IDX)
        self.expected_classes = list(FOLDER_TO_IDX.keys())
        self.results: Dict[str, Any] = {}

    def run_analysis(self) -> Dict[str, Any]:
        """Runs complete analysis pipeline on dataset directory."""
        logger.info(f"Starting dataset analysis on: {self.data_dir.resolve()}")
        logger.info(f"Expected Classes: {', '.join(CLASS_NAMES)}")
        
        if not self.data_dir.exists():
            raise FileNotFoundError(f"Dataset directory does not exist: {self.data_dir}")

        image_records = []
        corrupted_files = []
        unsupported_files = []
        hash_map = defaultdict(list)
        phash_map = defaultdict(list)
        class_counts = {cls: 0 for cls in self.expected_classes}

        # Inspect all class folders
        for class_folder_name in self.expected_classes:
            class_folder = self.data_dir / class_folder_name
            if not class_folder.exists():
                logger.warning(f"Expected class folder missing: {class_folder}")
                continue

            # Find all files in class directory
            for file_path in class_folder.rglob("*"):
                if file_path.is_dir():
                    continue

                is_valid, category, err_msg, dims = is_valid_image(file_path)

                if category == "UNSUPPORTED":
                    unsupported_files.append({
                        "file_path": safe_relative_path(file_path),
                        "filename": file_path.name,
                        "class": class_folder_name,
                        "reason": err_msg
                    })
                    logger.info(f"Ignored non-image file: {file_path.name}")
                    continue

                if not is_valid:
                    corrupted_files.append({
                        "file_path": safe_relative_path(file_path),
                        "filename": file_path.name,
                        "class": class_folder_name,
                        "error": err_msg
                    })
                    logger.warning(f"Corrupted image detected: {file_path.name} ({err_msg})")
                    continue

                width, height = dims
                file_size_kb = round(file_path.stat().st_size / 1024, 2)
                file_md5 = compute_md5(file_path)
                hash_map[file_md5].append(safe_relative_path(file_path))

                # Perceptual hash for near-duplicate detection
                phash_val = None
                if HAS_IMAGEHASH:
                    try:
                        with Image.open(file_path) as img:
                            phash_val = str(imagehash.phash(img))
                            phash_map[phash_val].append(safe_relative_path(file_path))
                    except Exception:
                        pass

                class_counts[class_folder_name] += 1
                image_records.append({
                    "file_path": safe_relative_path(file_path),
                    "class_folder": class_folder_name,
                    "class": IDX_TO_CLASS[FOLDER_TO_IDX[class_folder_name]],
                    "label_idx": FOLDER_TO_IDX[class_folder_name],
                    "width": width,
                    "height": height,
                    "aspect_ratio": round(width / height, 3),
                    "size_kb": file_size_kb,
                    "md5": file_md5,
                    "phash": phash_val
                })

        # Identify exact duplicates (MD5 collision)
        exact_duplicates = [
            {"hash": h, "files": files} for h, files in hash_map.items() if len(files) > 1
        ]

        # Identify near duplicates (pHash collision)
        near_duplicates = [
            {"phash": ph, "files": files} for ph, files in phash_map.items() if len(files) > 1
        ]

        df = pd.DataFrame(image_records)

        # Class balance calculation
        total_valid_images = len(df)
        imbalance_report = {}
        overall_balance_status = "No Data"

        if total_valid_images > 0:
            counts = [class_counts[cls] for cls in self.expected_classes]
            max_count = max(counts) if counts else 0
            min_ratio = 1.0

            for cls in self.expected_classes:
                cnt = class_counts.get(cls, 0)
                pct = round((cnt / total_valid_images) * 100, 2)
                ratio_to_max = round(cnt / max_count, 3) if max_count > 0 else 0.0
                if ratio_to_max < min_ratio:
                    min_ratio = ratio_to_max

                imbalance_report[cls] = {
                    "display_name": IDX_TO_CLASS[FOLDER_TO_IDX[cls]],
                    "count": cnt,
                    "percentage": pct,
                    "ratio_to_majority": ratio_to_max
                }

            if min_ratio >= 0.80:
                overall_balance_status = "Balanced"
            elif min_ratio >= 0.50:
                overall_balance_status = "Moderately imbalanced"
            else:
                overall_balance_status = "Highly imbalanced"

        # Dimension statistics
        dim_stats = {}
        if not df.empty:
            dim_stats = {
                "min_width": int(df["width"].min()),
                "max_width": int(df["width"].max()),
                "mean_width": round(float(df["width"].mean()), 1),
                "min_height": int(df["height"].min()),
                "max_height": int(df["height"].max()),
                "mean_height": round(float(df["height"].mean()), 1),
                "mean_aspect_ratio": round(float(df["aspect_ratio"].mean()), 3),
                "min_size_kb": float(df["size_kb"].min()),
                "max_size_kb": float(df["size_kb"].max()),
                "mean_size_kb": round(float(df["size_kb"].mean()), 1)
            }

        self.results = {
            "summary": {
                "dataset_path": str(self.data_dir),
                "total_files_scanned": len(image_records) + len(corrupted_files) + len(unsupported_files),
                "valid_images": len(image_records),
                "corrupted_images_count": len(corrupted_files),
                "unsupported_files_count": len(unsupported_files),
                "exact_duplicate_groups": len(exact_duplicates),
                "near_duplicate_groups": len(near_duplicates),
                "balance_status": overall_balance_status,
                "classes_found": [cls for cls, cnt in class_counts.items() if cnt > 0],
                "missing_classes": [cls for cls, cnt in class_counts.items() if cnt == 0]
            },
            "class_distribution": imbalance_report,
            "dimension_statistics": dim_stats,
            "corrupted_files": corrupted_files,
            "unsupported_files": unsupported_files,
            "exact_duplicates": exact_duplicates,
            "near_duplicates": near_duplicates
        }

        # Print console summary
        logger.info(f"Total valid images: {len(image_records)}")
        for cls in self.expected_classes:
            display = IDX_TO_CLASS[FOLDER_TO_IDX[cls]]
            cnt = class_counts.get(cls, 0)
            logger.info(f"{display}: {cnt}")
        logger.info(f"Corrupted images: {len(corrupted_files)}")
        logger.info(f"Ignored non-image files: {len(unsupported_files)}")
        logger.info(f"Exact duplicate groups: {len(exact_duplicates)}")

        # Save Reports & Visualizations
        self._save_json_report()
        self._save_markdown_summary()
        if not df.empty:
            self._generate_visualizations(df)

        logger.info("Dataset analysis completed successfully.")
        return self.results

    def _save_json_report(self):
        json_path = self.output_dir / "dataset_metrics.json"
        with open(json_path, "w", encoding="utf-8") as f:
            json.dump(self.results, f, indent=2)
        logger.info(f"Saved JSON metrics to: {json_path}")

    def _save_markdown_summary(self):
        md_path = self.output_dir / "dataset_summary.md"
        summary = self.results["summary"]
        dist = self.results["class_distribution"]
        dims = self.results["dimension_statistics"]

        content = [
            "# Sugarcane Leaf Disease Dataset Analysis Report",
            "",
            "## 1. Summary Statistics",
            f"- **Target Directory**: `{summary['dataset_path']}`",
            f"- **Total Files Evaluated**: `{summary['total_files_scanned']}`",
            f"- **Valid Images**: `{summary['valid_images']}`",
            f"- **Corrupted Image Files**: `{summary['corrupted_images_count']}`",
            f"- **Ignored Non-Image Files**: `{summary['unsupported_files_count']}`",
            f"- **Exact Duplicate Groups (MD5)**: `{summary['exact_duplicate_groups']}`",
            f"- **Near Duplicate Groups (pHash)**: `{summary['near_duplicate_groups']}`",
            f"- **Overall Balance Status**: **{summary['balance_status']}**",
            f"- **Missing Expected Classes**: `{summary['missing_classes'] or 'None'}`",
            "",
            "## 2. Class Distribution & Imbalance",
            "| Class | Folder | Count | Percentage | Ratio to Majority |",
            "| :--- | :--- | :---: | :---: | :---: |"
        ]

        total_cnt = 0
        for cls, d in dist.items():
            total_cnt += d["count"]
            content.append(f"| **{d['display_name']}** | `{cls}` | {d['count']} | {d['percentage']}% | {d['ratio_to_majority']} |")

        content.append(f"| **Total** | - | **{total_cnt}** | **100%** | - |")

        content.extend([
            "",
            "## 3. Image Dimensions & Size Statistics",
        ])

        if dims:
            content.extend([
                f"- **Width (px)**: Min: {dims['min_width']}, Max: {dims['max_width']}, Mean: {dims['mean_width']}",
                f"- **Height (px)**: Min: {dims['min_height']}, Max: {dims['max_height']}, Mean: {dims['mean_height']}",
                f"- **Aspect Ratio (W/H)**: Mean: {dims['mean_aspect_ratio']}",
                f"- **File Size (KB)**: Min: {dims['min_size_kb']} KB, Max: {dims['max_size_kb']} KB, Mean: {dims['mean_size_kb']} KB"
            ])
        else:
            content.append("*No valid images found for dimension statistics.*")

        with open(md_path, "w", encoding="utf-8") as f:
            f.write("\n".join(content))
        logger.info(f"Saved Markdown summary to: {md_path}")

    def _generate_visualizations(self, df: pd.DataFrame):
        """Generates distribution and dimension charts."""
        sns.set_theme(style="whitegrid")

        # 1. Class Distribution Bar Plot (Ordered by CLASS_NAMES)
        plt.figure(figsize=(10, 5))
        ordered_classes = [c for c in CLASS_NAMES if c in df["class"].values]
        palette = sns.color_palette("Set2", len(ordered_classes))
        
        ax = sns.countplot(
            data=df,
            x="class",
            order=ordered_classes,
            palette=palette,
            hue="class",
            legend=False
        )
        plt.title("Class Distribution — Sugarcane Leaf Disease Dataset", fontsize=14, fontweight="bold")
        plt.xlabel("Disease Class", fontsize=12)
        plt.ylabel("Number of Images", fontsize=12)
        plt.xticks(rotation=15)
        
        for p in ax.patches:
            height = p.get_height()
            if not np.isnan(height) and height > 0:
                ax.annotate(f'{int(height)}',
                            (p.get_x() + p.get_width() / 2., height),
                            ha='center', va='bottom', fontsize=10, fontweight='bold',
                            xytext=(0, 3), textcoords='offset points')

        plt.tight_layout()
        chart_dist_path = self.output_dir / "class_distribution.png"
        plt.savefig(chart_dist_path, dpi=300)
        plt.close()

        # 2. Image Resolutions Scatter & Histograms
        fig, axes = plt.subplots(1, 2, figsize=(14, 5))
        
        sns.scatterplot(
            data=df, x="width", y="height", hue="class", alpha=0.7, ax=axes[0]
        )
        axes[0].set_title("Image Resolutions (Width vs. Height)", fontsize=12, fontweight="bold")
        axes[0].set_xlabel("Width (px)")
        axes[0].set_ylabel("Height (px)")
        axes[0].axvline(224, color="red", linestyle="--", alpha=0.5, label="Target (224x224)")
        axes[0].axhline(224, color="red", linestyle="--", alpha=0.5)
        axes[0].legend()

        sns.histplot(data=df, x="size_kb", kde=True, ax=axes[1], color="teal")
        axes[1].set_title("File Size Distribution (KB)", fontsize=12, fontweight="bold")
        axes[1].set_xlabel("Size in Kilobytes")
        axes[1].set_ylabel("Frequency")

        plt.tight_layout()
        chart_res_path = self.output_dir / "dimension_distributions.png"
        plt.savefig(chart_res_path, dpi=300)
        plt.close()

        logger.info(f"Saved analysis plots to: {self.output_dir}")


def main():
    parser = argparse.ArgumentParser(description="Sugarcane Leaf Disease Dataset Analyzer")
    parser.add_argument("--data_dir", type=str, default=str(RAW_DATA_DIR), help="Path to raw dataset directory")
    parser.add_argument("--output_dir", type=str, default=None, help="Path to output report directory")
    args = parser.parse_args()

    analyzer = DatasetAnalyzer(data_dir=Path(args.data_dir), output_dir=Path(args.output_dir) if args.output_dir else None)
    analyzer.run_analysis()


if __name__ == "__main__":
    main()
