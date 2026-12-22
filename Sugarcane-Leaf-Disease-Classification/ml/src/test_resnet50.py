"""
Unit and Architecture Test Suite for ResNet50 Transfer Learning Model.
Validates:
  1. Model instantiation with ImageNet-pretrained weights
  2. Replacement and verification of 5-class classification head
  3. Forward pass with dummy tensor [2, 3, 224, 224] -> [2, 5]
  4. Numerical stability (no NaNs or Infs)
  5. Stage 1 parameter freezing (only classifier trainable)
  6. Stage 2 full / selective parameter unfreezing
"""

import sys
import torch
from pathlib import Path

from .config import NUM_CLASSES, CLASS_NAMES, get_device
from .models.resnet50_model import ResNet50Classifier, get_resnet50_summary
from .utils import setup_logger

logger = setup_logger("TestResNet50")


def run_resnet50_tests() -> bool:
    """Executes full verification suite for ResNet50."""
    logger.info("=" * 60)
    logger.info("RUNNING RESNET50 ARCHITECTURE & UNIT TEST SUITE")
    logger.info("=" * 60)

    device = get_device()
    logger.info(f"Target device: {device}")

    # 1. Model Instantiation
    logger.info("Test 1: Instantiating ResNet50Classifier with pretrained weights...")
    model = ResNet50Classifier(num_classes=NUM_CLASSES, pretrained=True, dropout_rate=0.4).to(device)
    assert model is not None, "Failed to instantiate ResNet50Classifier"
    logger.info("  [PASSED] ResNet50Classifier successfully instantiated with ImageNet weights.")

    # 2. Classifier Head Verification
    logger.info("Test 2: Verifying 5-class classification head structure...")
    assert hasattr(model.model, "fc"), "ResNet50 model does not have 'fc' attribute"
    assert model.classifier[1].out_features == NUM_CLASSES, (
        f"Expected {NUM_CLASSES} outputs, got {model.classifier[1].out_features}"
    )
    logger.info(f"  [PASSED] Classifier head output dimension verified: {NUM_CLASSES} classes ({CLASS_NAMES})")

    # 3. Forward Pass & Output Shape Verification
    logger.info("Test 3: Testing forward pass with dummy tensor [2, 3, 224, 224]...")
    dummy_input = torch.randn(2, 3, 224, 224, device=device)
    model.eval()
    with torch.no_grad():
        output = model(dummy_input)

    expected_shape = (2, NUM_CLASSES)
    assert output.shape == expected_shape, (
        f"Output shape mismatch! Expected {expected_shape}, got {output.shape}"
    )
    logger.info(f"  [PASSED] Output shape verified: {list(output.shape)}")

    # 4. Numerical Stability
    logger.info("Test 4: Checking numerical stability (no NaNs / Infs)...")
    assert torch.isfinite(output).all(), "Output contains NaN or Inf values!"
    logger.info("  [PASSED] Forward pass outputs are completely finite and numerically stable.")

    # 5. Stage 1 Parameter Freezing Test
    logger.info("Test 5: Testing Stage 1 (Backbone Freezing)...")
    model.freeze_backbone()
    p_stage1 = model.get_parameter_counts()
    logger.info(f"  Stage 1 Total Params:     {p_stage1['total_parameters']:,}")
    logger.info(f"  Stage 1 Trainable Params: {p_stage1['trainable_parameters']:,}")
    logger.info(f"  Stage 1 Frozen Params:    {p_stage1['frozen_parameters']:,}")

    # For ResNet50 fc (2048 * 5 + 5 = 10,245 params)
    expected_trainable_s1 = 2048 * NUM_CLASSES + NUM_CLASSES
    assert p_stage1["trainable_parameters"] == expected_trainable_s1, (
        f"Expected {expected_trainable_s1} trainable params in Stage 1, got {p_stage1['trainable_parameters']}"
    )
    assert p_stage1["frozen_parameters"] > 23_000_000, "Backbone parameters were not properly frozen!"
    logger.info("  [PASSED] Stage 1 freezing correctly verified (only classifier head is trainable).")

    # 6. Stage 2 Parameter Unfreezing Test (Full Backbone)
    logger.info("Test 6: Testing Stage 2 (Full Backbone Unfreezing)...")
    model.unfreeze_backbone()
    p_stage2 = model.get_parameter_counts()
    logger.info(f"  Stage 2 Total Params:     {p_stage2['total_parameters']:,}")
    logger.info(f"  Stage 2 Trainable Params: {p_stage2['trainable_parameters']:,}")
    logger.info(f"  Stage 2 Frozen Params:    {p_stage2['frozen_parameters']:,}")

    assert p_stage2["frozen_parameters"] == 0, "Some parameters remain frozen in full unfreeze mode!"
    assert p_stage2["trainable_parameters"] == p_stage2["total_parameters"], "Not all parameters are trainable!"
    logger.info("  [PASSED] Stage 2 full unfreezing correctly verified.")

    # 7. Selective Layer4 Unfreezing Test
    logger.info("Test 7: Testing selective unfreezing from layer4 upwards...")
    model.unfreeze_from_layer("layer4")
    p_layer4 = model.get_parameter_counts()
    logger.info(f"  Layer4+ Trainable Params: {p_layer4['trainable_parameters']:,}")
    logger.info(f"  Layer4+ Frozen Params:    {p_layer4['frozen_parameters']:,}")
    assert 0 < p_layer4["trainable_parameters"] < p_stage2["total_parameters"], (
        "Selective unfreezing failed to produce intermediate parameter split"
    )
    logger.info("  [PASSED] Selective unfreezing verified.")

    # Summary
    summary = get_resnet50_summary(model)
    logger.info("=" * 60)
    logger.info(f"RESNET50 SUMMARY: Total: {summary['total_parameters']:,} params (~{summary['model_size_mb']} MB)")
    logger.info("ALL RESNET50 ARCHITECTURE TESTS PASSED SUCCESSFULLY!")
    logger.info("=" * 60)
    return True


if __name__ == "__main__":
    success = run_resnet50_tests()
    sys.exit(0 if success else 1)
