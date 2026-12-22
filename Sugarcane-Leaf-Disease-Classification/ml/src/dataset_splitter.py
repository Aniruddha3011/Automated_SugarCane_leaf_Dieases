"""
Dataset Splitter Module for Sugarcane Leaf Disease Classification.
Implements stratified splitting (Train / Validation / Test) ensuring Zero Data Leakage.
Supports 5 classes: Healthy, Mosaic, Red Rot, Rust, Yellow Disease.
"""

import shutil
import json
import argparse
from pathlib import Path
from collections import defaultdict
from typing import Any, Dict, List, Tuple

import pandas as pd
from sklearn.model_selection import train_test_split

from .config import (
    BASE_DIR,
    RAW_DATA_DIR,
    TRAIN_DATA_DIR,
    VAL_DATA_DIR,
    TEST_DATA_DIR,
    REPORTS_DIR,
    FOLDER_TO_IDX,
    IDX_TO_CLASS,
    CLASS_NAMES,
    verify_class_mapping,
    load_yaml_config,
)
from .utils import is_valid_image, compute_md5, setup_logger, ensure_directory, safe_relative_path

logger = setup_logger("DatasetSplitter")


class DatasetSplitter:
    """Handles strict stratified Train/Val/Test splitting with zero data leakage."""

    def __init__(
        self,
        raw_dir: Path = RAW_DATA_DIR,
        train_dir: Path = TRAIN_DATA_DIR,
        val_dir: Path = VAL_DATA_DIR,
        test_dir: Path = TEST_DATA_DIR,
        train_ratio: float = 0.70,
        val_ratio: float = 0.15,
        test_ratio: float = 0.15,
        random_seed: int = 42,
        deduplicate: bool = True
    ):
        self.raw_dir = Path(raw_dir)
        self.train_dir = Path(train_dir)
        self.val_dir = Path(val_dir)
        self.test_dir = Path(test_dir)
        
        self.train_ratio = train_ratio
        self.val_ratio = val_ratio
        self.test_ratio = test_ratio
        self.random_seed = random_seed
        self.deduplicate = deduplicate

        # Verify class mapping
        verify_class_mapping(FOLDER_TO_IDX)
        self.classes = list(FOLDER_TO_IDX.keys())

        total = round(train_ratio + val_ratio + test_ratio, 4)
        if total != 1.0:
            raise ValueError(f"Split ratios must sum to 1.0 (got {total})")

    def collect_clean_dataset(self) -> pd.DataFrame:
        """Gathers valid images from raw directory and filters corrupted/unsupported/duplicate files."""
        records = []
        seen_hashes = set()
        corrupted_count = 0
        unsupported_count = 0
        duplicate_count = 0

        for class_name in self.classes:
            class_dir = self.raw_dir / class_name
            if not class_dir.exists():
                logger.warning(f"Class folder not found: {class_dir}")
                continue

            for file_path in class_dir.rglob("*"):
                if file_path.is_dir():
                    continue

                valid, category, err, _ = is_valid_image(file_path)

                if category == "UNSUPPORTED":
                    unsupported_count += 1
                    logger.debug(f"Ignored non-image file: {file_path.name}")
                    continue

                if not valid:
                    corrupted_count += 1
                    logger.warning(f"Skipping corrupted image: {file_path.name} ({err})")
                    continue

                file_hash = compute_md5(file_path)
                if self.deduplicate and file_hash in seen_hashes:
                    duplicate_count += 1
                    logger.info(f"Skipping duplicate image (MD5 match): {file_path.name}")
                    continue

                seen_hashes.add(file_hash)
                records.append({
                    "file_path": file_path,
                    "filename": file_path.name,
                    "class": class_name,
                    "display_name": IDX_TO_CLASS[FOLDER_TO_IDX[class_name]],
                    "label_idx": FOLDER_TO_IDX[class_name],
                    "hash": file_hash
                })

        logger.info(
            f"Dataset scanned: {len(records)} clean images "
            f"(Corrupted filtered: {corrupted_count}, Duplicates filtered: {duplicate_count}, "
            f"Ignored non-image files: {unsupported_count})"
        )
        return pd.DataFrame(records)

    def split_and_distribute(self, clean_existing: bool = True, output_manifest_dir: Path = None) -> Dict[str, Any]:
        """Performs stratified split and copies clean files into train/val/test folders."""
        df = self.collect_clean_dataset()
        if df.empty:
            raise RuntimeError(f"No valid images found in {self.raw_dir}. Please ensure raw dataset is populated.")

        # Check that we have enough samples per class for stratification
        class_counts = df["class"].value_counts().to_dict()
        for cls in self.classes:
            cnt = class_counts.get(cls, 0)
            if cnt < 3:
                raise ValueError(f"Class '{cls}' has only {cnt} samples, which is insufficient for a 3-way stratified split.")

        # Stratified Split:
        # Step 1: Split into Train (70%) and Temp (30% -> Val + Test)
        temp_ratio = self.val_ratio + self.test_ratio
        train_df, temp_df = train_test_split(
            df,
            test_size=temp_ratio,
            stratify=df["class"],
            random_state=self.random_seed
        )

        # Step 2: Split Temp into Validation (15%) and Test (15%)
        val_relative_ratio = self.val_ratio / temp_ratio
        val_df, test_df = train_test_split(
            temp_df,
            test_size=(1.0 - val_relative_ratio),
            stratify=temp_df["class"],
            random_state=self.random_seed
        )

        # Clean existing destination directories if requested
        if clean_existing:
            for d in [self.train_dir, self.val_dir, self.test_dir]:
                if d.exists():
                    shutil.rmtree(d)

        # Copy files to respective folders
        split_plan = [
            ("train", train_df, self.train_dir),
            ("validation", val_df, self.val_dir),
            ("test", test_df, self.test_dir)
        ]

        manifest = {"train": [], "validation": [], "test": []}
        split_stats = defaultdict(dict)

        for split_name, split_subset, target_dir in split_plan:
            logger.info(f"Distributing {len(split_subset)} images to {split_name} split ({round(len(split_subset)/len(df)*100, 1)}%)...")
            
            # Ensure all class folders exist in target split
            for cls in self.classes:
                ensure_directory(target_dir / cls)

            for _, row in split_subset.iterrows():
                dest_dir = target_dir / row["class"]
                dest_file = dest_dir / row["filename"]
                
                # Copy file preserving metadata
                shutil.copy2(row["file_path"], dest_file)

                manifest[split_name].append({
                    "filename": row["filename"],
                    "class": row["class"],
                    "display_name": row["display_name"],
                    "original_path": safe_relative_path(row["file_path"]),
                    "dest_path": safe_relative_path(dest_file),
                    "hash": row["hash"]
                })

            # Record stats per class
            counts = split_subset["class"].value_counts().to_dict()
            for cls in self.classes:
                split_stats[split_name][cls] = counts.get(cls, 0)

        # Save manifest & report
        report_dir = Path(output_manifest_dir) if output_manifest_dir else REPORTS_DIR / "dataset_analysis"
        ensure_directory(report_dir)
        manifest_path = report_dir / "split_manifest.json"
        
        report_data = {
            "ratios": {
                "train": self.train_ratio,
                "validation": self.val_ratio,
                "test": self.test_ratio
            },
            "random_seed": self.random_seed,
            "counts": {
                "total_clean": len(df),
                "train": len(train_df),
                "validation": len(val_df),
                "test": len(test_df)
            },
            "distribution": split_stats,
            "manifest": manifest
        }

        with open(manifest_path, "w", encoding="utf-8") as f:
            json.dump(report_data, f, indent=2)

        logger.info(f"Split completed successfully! Manifest saved to: {manifest_path}")
        return report_data


def main():
    parser = argparse.ArgumentParser(description="Sugarcane Leaf Disease Dataset Splitter")
    parser.add_argument("--config", type=str, default=None, help="Path to YAML configuration")
    parser.add_argument("--raw_dir", type=str, default=str(RAW_DATA_DIR))
    parser.add_argument("--train_dir", type=str, default=str(TRAIN_DATA_DIR))
    parser.add_argument("--val_dir", type=str, default=str(VAL_DATA_DIR))
    parser.add_argument("--test_dir", type=str, default=str(TEST_DATA_DIR))
    parser.add_argument("--train_ratio", type=float, default=0.70)
    parser.add_argument("--val_ratio", type=float, default=0.15)
    parser.add_argument("--test_ratio", type=float, default=0.15)
    parser.add_argument("--seed", type=int, default=42)
    args = parser.parse_args()

    cfg = load_yaml_config(args.config) if args.config else load_yaml_config()
    split_cfg = cfg.get("split", {})

    splitter = DatasetSplitter(
        raw_dir=Path(args.raw_dir),
        train_dir=Path(args.train_dir),
        val_dir=Path(args.val_dir),
        test_dir=Path(args.test_dir),
        train_ratio=split_cfg.get("train_ratio", args.train_ratio),
        val_ratio=split_cfg.get("val_ratio", args.val_ratio),
        test_ratio=split_cfg.get("test_ratio", args.test_ratio),
        random_seed=split_cfg.get("random_seed", args.seed)
    )
    splitter.split_and_distribute()


if __name__ == "__main__":
    main()
