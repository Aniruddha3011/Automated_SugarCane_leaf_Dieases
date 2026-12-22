# ResNet50 Transfer Learning Architecture & Strategy

## 1. Overview
This module implements transfer learning using a deep 50-layer Residual Network (`ResNet50`) initialized with official `ImageNet-1K (v2)` pretrained weights (`torchvision.models.ResNet50_Weights.DEFAULT`). 

Transfer learning leverages rich visual representations (edges, textures, spatial hierarchies) learned from 1.28 million natural images to classify sugarcane leaf diseases with high feature sensitivity.

---

## 2. Model Structure & Replacement of Classifier

1. **Backbone**:
   - `Conv1` ($7 \times 7$, 64 channels, stride 2) + `MaxPool2d` ($3 \times 3$, stride 2)
   - `Layer1`: 3 Bottleneck Residual Blocks (256 channels)
   - `Layer2`: 4 Bottleneck Residual Blocks (512 channels)
   - `Layer3`: 6 Bottleneck Residual Blocks (1024 channels)
   - `Layer4`: 3 Bottleneck Residual Blocks (2048 channels)
   - `AdaptiveAvgPool2d((1, 1))` $\to$ 2048-dimensional feature embedding vector
2. **Classifier Head**:
   - Original 1000-class ImageNet linear projection replaced with:
   ```python
   nn.Sequential(
       nn.Dropout(p=0.40),
       nn.Linear(in_features=2048, out_features=5)
   )
   ```

---

## 3. Parameter Statistics

| State / Stage | Trainable Parameters | Frozen Parameters | Total Parameters | Model Size (FP32) |
| :--- | :---: | :---: | :---: | :---: |
| **Stage 1 (Feature Extraction)** | **10,245** | 23,508,032 | 23,518,277 | ~89.7 MB |
| **Stage 2 (Layer4+ Fine-Tuning)**| **14,974,981**| 8,543,296 | 23,518,277 | ~89.7 MB |
| **Full Unfrozen Backbone** | **23,518,277**| 0 | 23,518,277 | ~89.7 MB |

---

## 4. Two-Stage Training Protocol

### Stage 1: Feature Extraction
- **Freezing**: All residual backbone parameters frozen (`requires_grad = False`).
- **Goal**: Train classifier head weights without destroying pretrained feature representations.
- **Optimizer**: AdamW ($\text{lr} = 0.001$, $\text{weight\_decay} = 10^{-4}$).
- **Loss**: Dynamic class-weighted Cross-Entropy Loss.

### Stage 2: Deep Layer Fine-Tuning
- **Unfreezing**: Deep Bottleneck blocks (`layer4` + `fc`) unfrozen.
- **Goal**: Adapt high-level receptive fields to subtle chlorotic streaks (Mosaic), spore pustules (Rust), and red lesion margins (Red Rot).
- **Optimizer**: AdamW with conservative learning rate ($\text{lr} = 0.0001$, $\text{weight\_decay} = 10^{-4}$).
- **LR Scheduler**: `ReduceLROnPlateau` ($\text{factor} = 0.5$, $\text{patience} = 2$, $\text{min\_lr} = 10^{-7}$).
- **Early Stopping**: Monitored on validation loss ($\text{patience} = 4$).
