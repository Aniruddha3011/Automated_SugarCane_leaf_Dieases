"""
Model Verification Script for CustomCNN Baseline.
Tests model instantiation, device movement, forward pass, output shape, and parameter counts.
"""

import sys
import torch

from .config import NUM_CLASSES, IMAGE_HEIGHT, IMAGE_WIDTH, get_device
from .models.custom_cnn import CustomCNN, get_model_summary


def test_custom_cnn():
    print("=" * 60)
    print("CUSTOM CNN BASELINE MODEL VERIFICATION")
    print("=" * 60)

    device = get_device()
    print(f"Device: {device}")

    # 1. Instantiate Model
    model = CustomCNN(num_classes=NUM_CLASSES, dropout_rate=0.4).to(device)
    model.eval()

    # 2. Parameter Counts
    summary = get_model_summary(model)
    print(f"\nModel Parameter Summary:")
    print(f"  Total Parameters:         {summary['total_parameters']:,}")
    print(f"  Trainable Parameters:     {summary['trainable_parameters']:,}")
    print(f"  Non-trainable Parameters: {summary['non_trainable_parameters']:,}")

    # 3. Create Dummy Input
    batch_size = 2
    dummy_input = torch.randn(batch_size, 3, IMAGE_HEIGHT, IMAGE_WIDTH, device=device)
    print(f"\nInput Tensor Shape:  {list(dummy_input.shape)}")

    # 4. Forward Pass
    with torch.no_grad():
        output = model(dummy_input)

    print(f"Output Logits Shape: {list(output.shape)}")
    print(f"Sample Logits:\n{output.cpu().numpy()}")

    # 5. Assertions
    expected_shape = (batch_size, NUM_CLASSES)
    assert output.shape == expected_shape, f"Expected output shape {expected_shape}, got {output.shape}"
    assert torch.isfinite(output).all(), "Output logits contain NaN or Inf values!"
    assert not output.requires_grad, "Output should not require grad during eval mode"

    print("\n" + "=" * 60)
    print("MODEL VERIFICATION: PASSED")
    print("=" * 60)
    return True


def main():
    try:
        success = test_custom_cnn()
        sys.exit(0 if success else 1)
    except Exception as e:
        print(f"[ERROR] Model test failed: {e}")
        sys.exit(1)


if __name__ == "__main__":
    main()
