"""
Training Engine for CustomCNN Baseline on Sugarcane Leaf Disease Classification.
Features:
  - Class-weighted CrossEntropyLoss
  - Adam Optimizer with ReduceLROnPlateau Scheduler
  - Strict Early Stopping & Model Checkpointing
  - Comprehensive per-epoch Metrics & History logging
  - Optional Checkpoint Resume
"""

import os
import json
import time
import argparse
from pathlib import Path
from typing import Dict, Any, Optional, Tuple

import numpy as np
import torch
import torch.nn as nn
import torch.optim as optim
from torch.utils.data import DataLoader

from .config import (
    BASE_DIR,
    NUM_CLASSES,
    CLASS_NAMES,
    CLASS_TO_IDX,
    CHECKPOINTS_DIR,
    TRAINING_REPORTS_DIR,
    DEFAULT_TRAIN_CONFIG,
    BATCH_SIZE,
    get_device,
    set_seed,
    load_yaml_config,
)
from .dataset import (
    create_train_dataset,
    create_val_dataset,
    calculate_class_weights,
    get_class_distribution,
)
from .dataloader import create_dataloaders
from .models.custom_cnn import CustomCNN, get_model_summary
from .utils import setup_logger, ensure_directory

logger = setup_logger("Trainer")


def train_one_epoch(
    model: nn.Module,
    dataloader: DataLoader,
    criterion: nn.Module,
    optimizer: optim.Optimizer,
    device: torch.device,
    epoch: int,
    total_epochs: int
) -> Tuple[float, float]:
    """Runs a single training epoch and returns (mean_loss, accuracy_percentage)."""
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

        # Periodic batch logging
        if (batch_idx + 1) % 15 == 0 or (batch_idx + 1) == total_batches:
            batch_acc = (correct / total) * 100.0
            avg_batch_loss = running_loss / total
            logger.info(f"  Epoch [{epoch:02d}/{total_epochs:02d}] Step [{batch_idx+1:02d}/{total_batches:02d}] | Running Loss: {avg_batch_loss:.4f} | Running Acc: {batch_acc:5.1f}%")

    epoch_loss = running_loss / total if total > 0 else 0.0
    epoch_acc = (correct / total) * 100.0 if total > 0 else 0.0
    return epoch_loss, epoch_acc


def validate_one_epoch(
    model: nn.Module,
    dataloader: DataLoader,
    criterion: nn.Module,
    device: torch.device
) -> Tuple[float, float]:
    """Runs validation evaluation and returns (mean_loss, accuracy_percentage)."""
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


def train_model(
    epochs: int = 30,
    batch_size: int = BATCH_SIZE,
    learning_rate: float = 0.001,
    weight_decay: float = 0.0001,
    dropout: float = 0.4,
    use_class_weights: bool = True,
    scheduler_factor: float = 0.5,
    scheduler_patience: int = 3,
    scheduler_min_lr: float = 1e-6,
    early_stopping_patience: int = 7,
    early_stopping_min_delta: float = 0.0001,
    resume_checkpoint: Optional[str | Path] = None,
    seed: int = 42
) -> Dict[str, Any]:
    """
    Complete model training pipeline: data loading, optimization, scheduling,
    early stopping, history logging, and checkpointing.
    """
    start_time = time.time()
    set_seed(seed)
    
    # Configure CPU threading if on CPU
    if not torch.cuda.is_available():
        cpu_threads = os.cpu_count() or 8
        torch.set_num_threads(cpu_threads)

    device = get_device()

    ensure_directory(CHECKPOINTS_DIR)
    ensure_directory(TRAINING_REPORTS_DIR)

    logger.info("=" * 60)
    logger.info("STARTING CUSTOM CNN BASELINE TRAINING")
    logger.info("=" * 60)
    logger.info(f"Device: {device} (Threads: {torch.get_num_threads()})")
    logger.info(f"Target Epochs: {epochs} | Batch Size: {batch_size} | Learning Rate: {learning_rate}")

    # 1. Create DataLoaders (Train & Validation only)
    train_loader, val_loader, _ = create_dataloaders(
        batch_size=batch_size,
        num_workers=0,
        pin_memory=True,
        seed=seed
    )

    train_count = len(train_loader.dataset)
    val_count = len(val_loader.dataset)
    logger.info(f"Train samples: {train_count} ({len(train_loader)} batches)")
    logger.info(f"Validation samples: {val_count} ({len(val_loader)} batches)")

    # 2. Instantiate Model
    model = CustomCNN(num_classes=NUM_CLASSES, dropout_rate=dropout).to(device)
    summary = get_model_summary(model)
    logger.info(f"CustomCNN initialized (Total params: {summary['total_parameters']:,} | Trainable: {summary['trainable_parameters']:,})")

    # 3. Setup Loss Criterion (with dynamic class weights if enabled)
    if use_class_weights:
        class_weights = calculate_class_weights(train_loader.dataset).to(device)
        criterion = nn.CrossEntropyLoss(weight=class_weights)
        weights_str = ", ".join([f"{CLASS_NAMES[i]}: {w:.3f}" for i, w in enumerate(class_weights.tolist())])
        logger.info(f"Using class-weighted CrossEntropyLoss: [{weights_str}]")
    else:
        criterion = nn.CrossEntropyLoss()
        logger.info("Using standard CrossEntropyLoss (uniform weights)")

    # 4. Setup Optimizer & Scheduler
    optimizer = optim.Adam(model.parameters(), lr=learning_rate, weight_decay=weight_decay)
    scheduler = optim.lr_scheduler.ReduceLROnPlateau(
        optimizer,
        mode="min",
        factor=scheduler_factor,
        patience=scheduler_patience,
        min_lr=scheduler_min_lr
    )

    # 5. Tracking State & Resume capability
    start_epoch = 1
    best_val_loss = float("inf")
    best_val_acc = 0.0
    best_epoch = 0
    early_stop_counter = 0
    history = {
        "train_loss": [],
        "train_accuracy": [],
        "val_loss": [],
        "val_accuracy": [],
        "learning_rate": []
    }

    if resume_checkpoint and Path(resume_checkpoint).exists():
        ckpt_path = Path(resume_checkpoint)
        logger.info(f"Resuming training from checkpoint: {ckpt_path}")
        ckpt = torch.load(ckpt_path, map_location=device)
        model.load_state_dict(ckpt["model_state_dict"])
        optimizer.load_state_dict(ckpt["optimizer_state_dict"])
        if "scheduler_state_dict" in ckpt:
            scheduler.load_state_dict(ckpt["scheduler_state_dict"])
        start_epoch = ckpt.get("epoch", 0) + 1
        best_val_loss = ckpt.get("best_val_loss", float("inf"))
        best_val_acc = ckpt.get("best_val_acc", 0.0)
        history = ckpt.get("history", history)
        logger.info(f"Resumed successfully at epoch {start_epoch} (Previous best val loss: {best_val_loss:.4f})")

    best_checkpoint_path = CHECKPOINTS_DIR / "custom_cnn_best.pth"
    final_checkpoint_path = CHECKPOINTS_DIR / "custom_cnn_final.pth"
    history_json_path = TRAINING_REPORTS_DIR / "custom_cnn_history.json"

    # 6. Training Loop
    training_stopped_early = False
    for epoch in range(start_epoch, epochs + 1):
        current_lr = optimizer.param_groups[0]["lr"]

        t_loss, t_acc = train_one_epoch(model, train_loader, criterion, optimizer, device, epoch, epochs)
        v_loss, v_acc = validate_one_epoch(model, val_loader, criterion, device)

        # Step learning rate scheduler based on validation loss
        scheduler.step(v_loss)
        new_lr = optimizer.param_groups[0]["lr"]
        if new_lr < current_lr:
            logger.info(f"-> Learning rate reduced from {current_lr:.6f} to {new_lr:.6f}")

        # Update History
        history["train_loss"].append(round(t_loss, 5))
        history["train_accuracy"].append(round(t_acc, 2))
        history["val_loss"].append(round(v_loss, 5))
        history["val_accuracy"].append(round(v_acc, 2))
        history["learning_rate"].append(current_lr)

        logger.info(
            f"=== Summary Epoch [{epoch:02d}/{epochs:02d}] ===\n"
            f"  Train: Loss: {t_loss:.4f} | Accuracy: {t_acc:6.2f}%\n"
            f"  Val:   Loss: {v_loss:.4f} | Accuracy: {v_acc:6.2f}%\n"
            f"  LR:    {current_lr:.6f} | Current Best Val Loss: {min(best_val_loss, v_loss):.4f}"
        )

        # Check for Best Model Checkpoint
        if v_loss < (best_val_loss - early_stopping_min_delta):
            best_val_loss = v_loss
            best_val_acc = v_acc
            best_epoch = epoch
            early_stop_counter = 0

            # Save best checkpoint
            checkpoint_data = {
                "epoch": epoch,
                "model_state_dict": model.state_dict(),
                "optimizer_state_dict": optimizer.state_dict(),
                "scheduler_state_dict": scheduler.state_dict(),
                "best_val_loss": best_val_loss,
                "best_val_acc": best_val_acc,
                "history": history,
                "class_names": CLASS_NAMES,
                "class_to_idx": CLASS_TO_IDX,
                "training_config": {
                    "epochs": epochs,
                    "batch_size": batch_size,
                    "learning_rate": learning_rate,
                    "weight_decay": weight_decay,
                    "dropout": dropout,
                    "use_class_weights": use_class_weights,
                    "seed": seed
                }
            }
            torch.save(checkpoint_data, best_checkpoint_path)
            logger.info(f"*** New best model saved (Val Loss: {v_loss:.4f}, Val Acc: {v_acc:.2f}%) to: {best_checkpoint_path.name}")
        else:
            early_stop_counter += 1
            logger.info(f"No val loss improvement for {early_stop_counter}/{early_stopping_patience} epochs.")
            if early_stop_counter >= early_stopping_patience:
                logger.info(f"Early stopping triggered! No validation loss improvement for {early_stopping_patience} consecutive epochs.")
                training_stopped_early = True
                break

    total_training_time = round(time.time() - start_time, 2)

    # 7. Save Final Checkpoint
    final_checkpoint_data = {
        "epoch": epoch,
        "model_state_dict": model.state_dict(),
        "optimizer_state_dict": optimizer.state_dict(),
        "scheduler_state_dict": scheduler.state_dict(),
        "best_val_loss": best_val_loss,
        "best_val_acc": best_val_acc,
        "history": history,
        "class_names": CLASS_NAMES,
        "class_to_idx": CLASS_TO_IDX,
        "total_training_time_sec": total_training_time
    }
    torch.save(final_checkpoint_data, final_checkpoint_path)
    logger.info(f"Final model checkpoint saved to: {final_checkpoint_path.name}")

    # 8. Save Training History JSON
    history_report = {
        "model_name": "CustomCNN",
        "total_epochs_run": epoch,
        "best_epoch": best_epoch,
        "best_val_loss": round(best_val_loss, 5),
        "best_val_accuracy": round(best_val_acc, 2),
        "final_train_loss": history["train_loss"][-1],
        "final_train_accuracy": history["train_accuracy"][-1],
        "total_training_time_seconds": total_training_time,
        "early_stopping_triggered": training_stopped_early,
        "epochs": list(range(1, len(history["train_loss"]) + 1)),
        "history": history
    }

    with open(history_json_path, "w", encoding="utf-8") as f:
        json.dump(history_report, f, indent=2)
    logger.info(f"Training history saved to: {history_json_path}")

    # 9. Overfitting Analysis Summary
    final_t_acc = history["train_accuracy"][-1]
    final_v_acc = history["val_accuracy"][-1]
    acc_gap = round(final_t_acc - final_v_acc, 2)

    logger.info("=" * 60)
    logger.info("TRAINING SUMMARY & OVERFITTING ANALYSIS")
    logger.info("=" * 60)
    logger.info(f"Total Epochs Run:        {epoch} (Best Epoch: {best_epoch})")
    logger.info(f"Best Validation Loss:    {best_val_loss:.4f}")
    logger.info(f"Best Validation Accuracy:{best_val_acc:.2f}%")
    logger.info(f"Final Training Accuracy: {final_t_acc:.2f}%")
    logger.info(f"Final Validation Accuracy:{final_v_acc:.2f}%")
    logger.info(f"Accuracy Gap (Train-Val):{acc_gap:+.2f}%")
    logger.info(f"Total Training Time:     {total_training_time:.1f}s ({round(total_training_time/60, 1)} min)")

    if acc_gap > 15.0:
        logger.warning(f"Potential overfitting detected: Training accuracy is {acc_gap}% higher than validation accuracy.")
    elif acc_gap < -5.0:
        logger.info(f"Underfitting or strong regularization observed: Validation accuracy exceeds training accuracy.")
    else:
        logger.info("Good generalization: Train and validation accuracies are closely aligned.")

    return history_report


def main():
    parser = argparse.ArgumentParser(description="Train CustomCNN Baseline Model")
    parser.add_argument("--epochs", type=int, default=30, help="Maximum training epochs")
    parser.add_argument("--batch_size", type=int, default=BATCH_SIZE, help="Batch size")
    parser.add_argument("--learning_rate", "--lr", type=float, default=0.001, help="Initial learning rate")
    parser.add_argument("--weight_decay", type=float, default=0.0001, help="L2 Weight decay")
    parser.add_argument("--dropout", type=float, default=0.4, help="Classifier dropout rate")
    parser.add_argument("--patience", type=int, default=7, help="Early stopping patience")
    parser.add_argument("--no_class_weights", action="store_true", help="Disable inverse-frequency class weights")
    parser.add_argument("--resume", type=str, default=None, help="Path to checkpoint to resume from")
    parser.add_argument("--seed", type=int, default=42, help="Random seed")
    args = parser.parse_args()

    # Load YAML config defaults if available
    yaml_cfg = load_yaml_config()
    train_cfg = yaml_cfg.get("training", {})

    epochs = args.epochs if args.epochs != 30 else train_cfg.get("epochs", 30)
    lr = args.learning_rate if args.learning_rate != 0.001 else train_cfg.get("learning_rate", 0.001)
    wd = args.weight_decay if args.weight_decay != 0.0001 else train_cfg.get("weight_decay", 0.0001)
    dropout = args.dropout if args.dropout != 0.4 else train_cfg.get("dropout", 0.4)
    use_weights = not args.no_class_weights if args.no_class_weights else train_cfg.get("use_class_weights", True)

    train_model(
        epochs=epochs,
        batch_size=args.batch_size,
        learning_rate=lr,
        weight_decay=wd,
        dropout=dropout,
        use_class_weights=use_weights,
        early_stopping_patience=args.patience,
        resume_checkpoint=args.resume,
        seed=args.seed
    )


if __name__ == "__main__":
    main()
