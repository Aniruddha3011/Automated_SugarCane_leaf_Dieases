"""
ResNet50 Transfer Learning Model Architecture for Sugarcane Leaf Disease Classification.
Uses ImageNet-pretrained ResNet50 with customizable classification head and multi-stage freezing support.
"""

from typing import Dict, Any, Optional
import torch
import torch.nn as nn
import torchvision.models as models
from torchvision.models import ResNet50_Weights

from ..config import NUM_CLASSES


class ResNet50Classifier(nn.Module):
    """
    ImageNet-Pretrained ResNet50 adapted for Sugarcane Leaf Disease Classification.
    Supports two-stage transfer learning:
      - Feature Extraction (Backbone frozen, classifier trained)
      - Fine-Tuning (Full backbone or selective deep layers unfrozen)
    """

    def __init__(
        self,
        num_classes: int = NUM_CLASSES,
        pretrained: bool = True,
        dropout_rate: float = 0.4
    ):
        super().__init__()
        self.num_classes = num_classes
        self.dropout_rate = dropout_rate
        self.is_pretrained = pretrained

        # 1. Load Pretrained Backbone
        if pretrained:
            weights = ResNet50_Weights.DEFAULT
            self.model = models.resnet50(weights=weights)
        else:
            self.model = models.resnet50(weights=None)

        in_features = self.model.fc.in_features  # 2048 for ResNet50

        # 2. Replace Classifier Head
        self.model.fc = nn.Sequential(
            nn.Dropout(p=dropout_rate),
            nn.Linear(in_features=in_features, out_features=num_classes)
        )

        self.classifier = self.model.fc

        # Verify output dimension
        linear_layer = self.classifier[1]
        assert linear_layer.out_features == num_classes, (
            f"Classifier out_features ({linear_layer.out_features}) does not match NUM_CLASSES ({num_classes})"
        )

    def freeze_backbone(self) -> None:
        """
        Freezes all parameters in the ResNet50 feature extractor.
        Only the newly attached classifier head remains trainable.
        """
        for param in self.model.parameters():
            param.requires_grad = False
        
        # Ensure classifier head is trainable
        for param in self.classifier.parameters():
            param.requires_grad = True

    def unfreeze_backbone(self) -> None:
        """
        Unfreezes all parameters across the entire network for full fine-tuning.
        """
        for param in self.model.parameters():
            param.requires_grad = True

    def unfreeze_from_layer(self, layer_name: str = "layer4") -> None:
        """
        Selectively unfreezes layers starting from layer_name onwards.
        Valid layers in ResNet50: 'layer1', 'layer2', 'layer3', 'layer4'.
        """
        valid_layers = ["conv1", "bn1", "layer1", "layer2", "layer3", "layer4", "fc"]
        if layer_name not in valid_layers:
            raise ValueError(f"Invalid layer_name '{layer_name}'. Must be one of {valid_layers}")

        # Start with all frozen
        self.freeze_backbone()

        start_unfreezing = False
        for name, child in self.model.named_children():
            if name == layer_name:
                start_unfreezing = True
            if start_unfreezing:
                for param in child.parameters():
                    param.requires_grad = True

    def get_parameter_counts(self) -> Dict[str, int]:
        """Dynamically computes parameter statistics."""
        total_params = sum(p.numel() for p in self.parameters())
        trainable_params = sum(p.numel() for p in self.parameters() if p.requires_grad)
        frozen_params = total_params - trainable_params
        return {
            "total_parameters": total_params,
            "trainable_parameters": trainable_params,
            "frozen_parameters": frozen_params
        }

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        """
        Forward pass producing raw unnormalized logits of shape [Batch, num_classes].
        """
        return self.model(x)


def get_resnet50_summary(model: ResNet50Classifier) -> Dict[str, Any]:
    """Generates detailed summary metrics for ResNet50Classifier."""
    counts = model.get_parameter_counts()
    return {
        "model_name": "ResNet50Classifier",
        "num_classes": model.num_classes,
        "is_pretrained": model.is_pretrained,
        "dropout_rate": model.dropout_rate,
        "total_parameters": counts["total_parameters"],
        "trainable_parameters": counts["trainable_parameters"],
        "frozen_parameters": counts["frozen_parameters"],
        "model_size_mb": round((counts["total_parameters"] * 4) / (1024 * 1024), 2)
    }
