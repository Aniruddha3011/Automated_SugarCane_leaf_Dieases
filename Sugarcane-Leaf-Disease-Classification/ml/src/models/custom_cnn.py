"""
Custom CNN Baseline Architecture for Sugarcane Leaf Disease Classification.
4-Stage Convolutional Feature Extractor with Batch Normalization, Dropout,
Adaptive Global Average Pooling, and Fully Connected Classifier.
"""

from typing import Dict, Any, Tuple
import torch
import torch.nn as nn

from ..config import NUM_CLASSES


class ConvBlock(nn.Module):
    """
    Standard dual-layer Convolutional Block:
    [Conv2d -> BatchNorm -> ReLU -> Conv2d -> BatchNorm -> ReLU -> MaxPool2d -> Dropout]
    """
    def __init__(
        self,
        in_channels: int,
        out_channels: int,
        pool: bool = True,
        dropout_p: float = 0.1
    ):
        super().__init__()
        self.conv1 = nn.Conv2d(in_channels, out_channels, kernel_size=3, padding=1, bias=False)
        self.bn1 = nn.BatchNorm2d(out_channels)
        self.relu1 = nn.ReLU(inplace=True)

        self.conv2 = nn.Conv2d(out_channels, out_channels, kernel_size=3, padding=1, bias=False)
        self.bn2 = nn.BatchNorm2d(out_channels)
        self.relu2 = nn.ReLU(inplace=True)

        self.pool = nn.MaxPool2d(kernel_size=2, stride=2) if pool else nn.Identity()
        self.dropout = nn.Dropout2d(p=dropout_p) if dropout_p > 0 else nn.Identity()

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        x = self.relu1(self.bn1(self.conv1(x)))
        x = self.relu2(self.bn2(self.conv2(x)))
        x = self.pool(x)
        x = self.dropout(x)
        return x


class CustomCNN(nn.Module):
    """
    Custom Deep Convolutional Baseline Network for 5-class Sugarcane Disease Classification.
    
    Architecture summary:
      - Stage 1: ConvBlock(3 -> 32) + MaxPool + Dropout(0.10)
      - Stage 2: ConvBlock(32 -> 64) + MaxPool + Dropout(0.15)
      - Stage 3: ConvBlock(64 -> 128) + MaxPool + Dropout(0.20)
      - Stage 4: ConvBlock(128 -> 256) + MaxPool + Dropout(0.25)
      - Head: AdaptiveAvgPool2d((1,1)) -> Flatten -> Linear(256 -> 128) -> BatchNorm1d -> ReLU -> Dropout -> Linear(128 -> NUM_CLASSES)
    """

    def __init__(self, num_classes: int = NUM_CLASSES, dropout_rate: float = 0.4):
        super().__init__()
        self.num_classes = num_classes
        self.dropout_rate = dropout_rate

        # 4 Convolutional Stages
        self.features = nn.Sequential(
            ConvBlock(in_channels=3, out_channels=32, pool=True, dropout_p=0.10),
            ConvBlock(in_channels=32, out_channels=64, pool=True, dropout_p=0.15),
            ConvBlock(in_channels=64, out_channels=128, pool=True, dropout_p=0.20),
            ConvBlock(in_channels=128, out_channels=256, pool=True, dropout_p=0.25)
        )

        # Adaptive Global Average Pooling
        self.global_pool = nn.AdaptiveAvgPool2d((1, 1))

        # Fully Connected Classifier
        self.classifier = nn.Sequential(
            nn.Flatten(),
            nn.Linear(256, 128, bias=False),
            nn.BatchNorm1d(128),
            nn.ReLU(inplace=True),
            nn.Dropout(p=dropout_rate),
            nn.Linear(128, num_classes)
        )

        # Initialize weights
        self._init_weights()

    def _init_weights(self):
        """Kaiming (He) normal initialization for conv layers, Xavier for linear."""
        for m in self.modules():
            if isinstance(m, nn.Conv2d):
                nn.init.kaiming_normal_(m.weight, mode="fan_out", nonlinearity="relu")
            elif isinstance(m, (nn.BatchNorm2d, nn.BatchNorm1d)):
                nn.init.constant_(m.weight, 1.0)
                nn.init.constant_(m.bias, 0.0)
            elif isinstance(m, nn.Linear):
                nn.init.xavier_uniform_(m.weight)
                if m.bias is not None:
                    nn.init.constant_(m.bias, 0.0)

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        """
        Forward pass returning raw unnormalized logits [Batch, num_classes].
        Softmax is NOT applied internally because CrossEntropyLoss combines LogSoftmax + NLLLoss.
        """
        x = self.features(x)
        x = self.global_pool(x)
        logits = self.classifier(x)
        return logits


def get_model_summary(model: nn.Module) -> Dict[str, int]:
    """Computes total, trainable, and non-trainable parameter counts dynamically."""
    total_params = sum(p.numel() for p in model.parameters())
    trainable_params = sum(p.numel() for p in model.parameters() if p.requires_grad)
    non_trainable_params = total_params - trainable_params

    return {
        "total_parameters": total_params,
        "trainable_parameters": trainable_params,
        "non_trainable_parameters": non_trainable_params
    }
