"""
Two-Stage Transfer Learning Engine for ResNet50 on Sugarcane Leaf Disease Classification.
Stage 1: Feature Extraction (Backbone frozen, train classifier head).
Stage 2: Fine-Tuning (Unfreeze deep layers / backbone with reduced learning rate).
"""

import os
import json
import time
import argparse
from pathlib import Path
from typing import Dict, Any, Optional, Tuple

import torch
import torch.nn as nn
import torch.optim as optim
from torch.utils.data import DataLoader

from .config import (
    NUM_CLASSES,
    CLASS_NAMES,
    CLASS_TO_IDX,
    CHECKPOINTS_DIR,
    TRAINING_REPORTS_DIR,
    BATCH_SIZE,
    get_device,
    set_seed,
)
from .dataset import calculate_class_weights
from .dataloader import create_dataloaders
from .models.resnet50_model import ResNet50Classifier, get_resnet50_summary
from .utils import setup_logger, ensure_directory

logger = setup_logger("ResNet50Trainer")


def train_one_epoch(
    model: nn.Module,
    dataloader: DataLoader,
    criterion: nn.Module,
    optimizer: optim.Optimizer,
    device: torch.device,
    stage: int,
    epoch: int,
    total_epochs: int
) -> Tuple[float, float]:
    """Runs a single training epoch and returns (mean_loss, accuracy_pct)."""
    model.train()
    running_loss = 0.0
    correct = 0
    total = 0
    total_batches = len(dataloader)

    for batch_idx, (images, targets) in enumerate(dataloader):
        images = images.to(device, non_blocking=True)
        targets = targets.to(device, non_blocking=True)

        optimizer.zero_grad()
        outputs = model(images)
        loss = criterion(outputs, targets)
        loss.backward()
        optimizer.step()

        running_loss += loss.item() * images.size(0)
        _, preds = outputs.max(1)
        correct += preds.eq(targets).sum().item()
        total += targets.size(0)

        if (batch_idx + 1) % 15 == 0 or (batch_idx + 1) == total_batches:
            batch_acc = (correct / total) * 100.0
            avg_batch_loss = running_loss / total
            logger.info(
                f"  Stage {stage} | Epoch [{epoch:02d}/{total_epochs:02d}] Step [{batch_idx+1:02d}/{total_batches:02d}] "
                f"| Loss: {avg_batch_loss:.4f} | Acc: {batch_acc:5.1f}%"
            )

    epoch_loss = running_loss / total if total > 0 else 0.0
    epoch_acc = (correct / total) * 100.0 if total > 0 else 0.0
    return epoch_loss, epoch_acc


def validate_one_epoch(
    model: nn.Module,
    dataloader: DataLoader,
    criterion: nn.Module,
    device: torch.device
) -> Tuple[float, float]:
    """Runs validation pass and returns (mean_loss, accuracy_pct)."""
    model.eval()
    running_loss = 0.0
    correct = 0
    total = 0

    with torch.no_grad():
        for images, targets in dataloader:
            images = images.to(device, non_blocking=True)
            targets = targets.to(device, non_blocking=True)

            outputs = model(images)
            loss = criterion(outputs, targets)

            running_loss += loss.item() * images.size(0)
            _, preds = outputs.max(1)
            correct += preds.eq(targets).sum().item()
            total += targets.size(0)

    epoch_loss = running_loss / total if total > 0 else 0.0
    epoch_acc = (correct / total) * 100.0 if total > 0 else 0.0
    return epoch_loss, epoch_acc


def train_resnet50(
    stage1_epochs: int = 3,
    stage2_epochs: int = 5,
    stage1_lr: float = 0.001,
    stage2_lr: float = 0.0001,
    batch_size: int = BATCH_SIZE,
    weight_decay: float = 0.0001,
    dropout: float = 0.4,
    unfreeze_layer: str = "layer4",
    use_class_weights: bool = True,
    early_stopping_patience: int = 4,
    early_stopping_min_delta: float = 0.0001,
    seed: int = 42
) -> Dict[str, Any]:
    """
    Executes full Two-Stage ResNet50 Transfer Learning Pipeline.
    Stage 1: Frozen backbone (train classifier head).
    Stage 2: Unfrozen deep layers / backbone (fine-tuning).
    """
    start_total_time = time.time()
    set_seed(seed)

    if not torch.cuda.is_available():
        cpu_threads = os.cpu_count() or 8
        torch.set_num_threads(cpu_threads)

    device = get_device()
    ensure_directory(CHECKPOINTS_DIR)
    ensure_directory(TRAINING_REPORTS_DIR)

    logger.info("=" * 60)
    logger.info("STARTING RESNET50 TRANSFER LEARNING PIPELINE")
    logger.info("=" * 60)
    logger.info(f"Device: {device} | CPU Threads: {torch.get_num_threads()}")
    logger.info(f"Stage 1 Epochs: {stage1_epochs} (lr={stage1_lr}) | Stage 2 Epochs: {stage2_epochs} (lr={stage2_lr})")

    # 1. Dataloaders (Train & Validation)
    train_loader, val_loader, _ = create_dataloaders(
        batch_size=batch_size,
        num_workers=0,
        pin_memory=True,
        seed=seed
    )

    # 2. Instantiate Model
    model = ResNet50Classifier(num_classes=NUM_CLASSES, pretrained=True, dropout_rate=dropout).to(device)

    # 3. Setup Criterion with Dynamic Class Weights
    if use_class_weights:
        class_weights = calculate_class_weights(train_loader.dataset).to(device)
        criterion = nn.CrossEntropyLoss(weight=class_weights)
        weights_str = ", ".join([f"{CLASS_NAMES[i]}: {w:.3f}" for i, w in enumerate(class_weights.tolist())])
        logger.info(f"Dynamic Class-Weighted Loss: [{weights_str}]")
    else:
        criterion = nn.CrossEntropyLoss()
        logger.info("Uniform CrossEntropyLoss")

    best_val_loss = float("inf")
    best_val_acc = 0.0
    best_epoch = 0
    best_stage = 1
    best_checkpoint_path = CHECKPOINTS_DIR / "resnet50_best.pth"
    final_checkpoint_path = CHECKPOINTS_DIR / "resnet50_final.pth"
    history_json_path = TRAINING_REPORTS_DIR / "resnet50_history.json"

    history = {
        "stage": [],
        "epoch": [],
        "train_loss": [],
        "train_accuracy": [],
        "val_loss": [],
        "val_accuracy": [],
        "learning_rate": []
    }

    global_epoch = 0

    # ==============================================================
    # STAGE 1: FEATURE EXTRACTION (Backbone Frozen)
    # ==============================================================
    stage1_start_time = time.time()
    logger.info("=" * 60)
    logger.info("STAGE 1: FEATURE EXTRACTION (Classifier Head Training)")
    logger.info("=" * 60)
    model.freeze_backbone()
    p_counts = model.get_parameter_counts()
    logger.info(f"Stage 1 Trainable Params: {p_counts['trainable_parameters']:,} / {p_counts['total_parameters']:,}")

    optimizer_s1 = optim.AdamW(filter(lambda p: p.requires_grad, model.parameters()), lr=stage1_lr, weight_decay=weight_decay)

    for ep in range(1, stage1_epochs + 1):
        global_epoch += 1
        current_lr = optimizer_s1.param_groups[0]["lr"]

        t_loss, t_acc = train_one_epoch(model, train_loader, criterion, optimizer_s1, device, stage=1, epoch=ep, total_epochs=stage1_epochs)
        v_loss, v_acc = validate_one_epoch(model, val_loader, criterion, device)

        history["stage"].append(1)
        history["epoch"].append(global_epoch)
        history["train_loss"].append(round(t_loss, 5))
        history["train_accuracy"].append(round(t_acc, 2))
        history["val_loss"].append(round(v_loss, 5))
        history["val_accuracy"].append(round(v_acc, 2))
        history["learning_rate"].append(current_lr)

        logger.info(
            f"=== Stage 1 Epoch [{ep:02d}/{stage1_epochs:02d}] (Global {global_epoch:02d}) ===\n"
            f"  Train: Loss: {t_loss:.4f} | Acc: {t_acc:5.2f}%\n"
            f"  Val:   Loss: {v_loss:.4f} | Acc: {v_acc:5.2f}%\n"
            f"  LR:    {current_lr:.6f}"
        )

        if v_loss < (best_val_loss - early_stopping_min_delta):
            best_val_loss = v_loss
            best_val_acc = v_acc
            best_epoch = global_epoch
            best_stage = 1
            ckpt = {
                "epoch": global_epoch,
                "stage": 1,
                "model_state_dict": model.state_dict(),
                "best_val_loss": best_val_loss,
                "best_val_acc": best_val_acc,
                "history": history,
                "class_names": CLASS_NAMES,
                "class_to_idx": CLASS_TO_IDX,
                "architecture": "ResNet50Classifier",
                "backbone_frozen": True
            }
            torch.save(ckpt, best_checkpoint_path)
            logger.info(f"*** New best checkpoint saved (Val Loss: {v_loss:.4f}, Val Acc: {v_acc:.2f}%) to: {best_checkpoint_path.name}")

    stage1_duration = round(time.time() - stage1_start_time, 2)
    logger.info(f"Stage 1 completed in {stage1_duration:.1f}s ({round(stage1_duration/60, 1)} min)")

    # ==============================================================
    # STAGE 2: FINE-TUNING (Deep Layers / Full Backbone Unfrozen)
    # ==============================================================
    stage2_start_time = time.time()
    logger.info("=" * 60)
    logger.info(f"STAGE 2: FINE-TUNING (Unfreezing from {unfreeze_layer})")
    logger.info("=" * 60)

    if unfreeze_layer == "all":
        model.unfreeze_backbone()
    else:
        model.unfreeze_from_layer(unfreeze_layer)

    p_counts = model.get_parameter_counts()
    logger.info(f"Stage 2 Trainable Params: {p_counts['trainable_parameters']:,} / {p_counts['total_parameters']:,}")

    optimizer_s2 = optim.AdamW(filter(lambda p: p.requires_grad, model.parameters()), lr=stage2_lr, weight_decay=weight_decay)
    scheduler_s2 = optim.lr_scheduler.ReduceLROnPlateau(
        optimizer_s2, mode="min", factor=0.5, patience=2, min_lr=1e-7
    )

    early_stop_counter = 0
    for ep in range(1, stage2_epochs + 1):
        global_epoch += 1
        current_lr = optimizer_s2.param_groups[0]["lr"]

        t_loss, t_acc = train_one_epoch(model, train_loader, criterion, optimizer_s2, device, stage=2, epoch=ep, total_epochs=stage2_epochs)
        v_loss, v_acc = validate_one_epoch(model, val_loader, criterion, device)

        scheduler_s2.step(v_loss)
        new_lr = optimizer_s2.param_groups[0]["lr"]
        if new_lr < current_lr:
            logger.info(f"-> Learning rate reduced from {current_lr:.6f} to {new_lr:.6f}")

        history["stage"].append(2)
        history["epoch"].append(global_epoch)
        history["train_loss"].append(round(t_loss, 5))
        history["train_accuracy"].append(round(t_acc, 2))
        history["val_loss"].append(round(v_loss, 5))
        history["val_accuracy"].append(round(v_acc, 2))
        history["learning_rate"].append(current_lr)

        logger.info(
            f"=== Stage 2 Epoch [{ep:02d}/{stage2_epochs:02d}] (Global {global_epoch:02d}) ===\n"
            f"  Train: Loss: {t_loss:.4f} | Acc: {t_acc:5.2f}%\n"
            f"  Val:   Loss: {v_loss:.4f} | Acc: {v_acc:5.2f}%\n"
            f"  LR:    {current_lr:.6f} | Current Best Val Loss: {min(best_val_loss, v_loss):.4f}"
        )

        if v_loss < (best_val_loss - early_stopping_min_delta):
            best_val_loss = v_loss
            best_val_acc = v_acc
            best_epoch = global_epoch
            best_stage = 2
            early_stop_counter = 0

            ckpt = {
                "epoch": global_epoch,
                "stage": 2,
                "model_state_dict": model.state_dict(),
                "best_val_loss": best_val_loss,
                "best_val_acc": best_val_acc,
                "history": history,
                "class_names": CLASS_NAMES,
                "class_to_idx": CLASS_TO_IDX,
                "architecture": "ResNet50Classifier",
                "backbone_frozen": False
            }
            torch.save(ckpt, best_checkpoint_path)
            logger.info(f"*** New best checkpoint saved (Val Loss: {v_loss:.4f}, Val Acc: {v_acc:.2f}%) to: {best_checkpoint_path.name}")
        else:
            early_stop_counter += 1
            logger.info(f"No val loss improvement for {early_stop_counter}/{early_stopping_patience} epochs.")
            if early_stop_counter >= early_stopping_patience:
                logger.info(f"Early stopping triggered in Stage 2 after {early_stopping_patience} epochs without improvement.")
                break

    stage2_duration = round(time.time() - stage2_start_time, 2)
    total_duration = round(time.time() - start_total_time, 2)

    # Save Final Checkpoint
    final_ckpt = {
        "epoch": global_epoch,
        "stage": 2,
        "model_state_dict": model.state_dict(),
        "best_val_loss": best_val_loss,
        "best_val_acc": best_val_acc,
        "history": history,
        "class_names": CLASS_NAMES,
        "class_to_idx": CLASS_TO_IDX,
        "total_training_time_sec": total_duration,
        "stage1_duration_sec": stage1_duration,
        "stage2_duration_sec": stage2_duration
    }
    torch.save(final_ckpt, final_checkpoint_path)
    logger.info(f"Final checkpoint saved to: {final_checkpoint_path.name}")

    # Save History JSON
    history_report = {
        "model_name": "ResNet50",
        "total_epochs_run": global_epoch,
        "best_epoch": best_epoch,
        "best_stage": best_stage,
        "best_val_loss": round(best_val_loss, 5),
        "best_val_accuracy": round(best_val_acc, 2),
        "final_train_loss": history["train_loss"][-1],
        "final_train_accuracy": history["train_accuracy"][-1],
        "stage1_epochs": stage1_epochs,
        "stage2_epochs": len(history["train_loss"]) - stage1_epochs,
        "stage1_duration_seconds": stage1_duration,
        "stage2_duration_seconds": stage2_duration,
        "total_training_time_seconds": total_duration,
        "history": history
    }

    with open(history_json_path, "w", encoding="utf-8") as f:
        json.dump(history_report, f, indent=2)
    logger.info(f"History report saved to: {history_json_path}")

    logger.info("=" * 60)
    logger.info("RESNET50 TRAINING COMPLETE")
    logger.info("=" * 60)
    logger.info(f"Total Duration:     {total_duration:.1f}s ({round(total_duration/60, 1)} min)")
    logger.info(f"Best Val Epoch:     {best_epoch} (Stage {best_stage})")
    logger.info(f"Best Val Loss:      {best_val_loss:.4f}")
    logger.info(f"Best Val Accuracy:  {best_val_acc:.2f}%")
    logger.info(f"Final Train Acc:    {history['train_accuracy'][-1]:.2f}%")
    logger.info(f"Final Val Acc:      {history['val_accuracy'][-1]:.2f}%")
    return history_report


def main():
    parser = argparse.ArgumentParser(description="Train ResNet50 Transfer Learning Model")
    parser.add_argument("--stage1_epochs", type=int, default=3, help="Stage 1 (Feature Extraction) epochs")
    parser.add_argument("--stage2_epochs", type=int, default=5, help="Stage 2 (Fine-Tuning) epochs")
    parser.add_argument("--stage1_lr", type=float, default=0.001, help="Stage 1 learning rate")
    parser.add_argument("--stage2_lr", type=float, default=0.0001, help="Stage 2 learning rate")
    parser.add_argument("--batch_size", type=int, default=BATCH_SIZE, help="Batch size")
    parser.add_argument("--unfreeze_layer", type=str, default="layer4", help="Layer to unfreeze from (or 'all')")
    parser.add_argument("--no_class_weights", action="store_true", help="Disable class weights")
    parser.add_argument("--seed", type=int, default=42, help="Random seed")
    args = parser.parse_args()

    train_resnet50(
        stage1_epochs=args.stage1_epochs,
        stage2_epochs=args.stage2_epochs,
        stage1_lr=args.stage1_lr,
        stage2_lr=args.stage2_lr,
        batch_size=args.batch_size,
        unfreeze_layer=args.unfreeze_layer,
        use_class_weights=not args.no_class_weights,
        seed=args.seed
    )


if __name__ == "__main__":
    main()
