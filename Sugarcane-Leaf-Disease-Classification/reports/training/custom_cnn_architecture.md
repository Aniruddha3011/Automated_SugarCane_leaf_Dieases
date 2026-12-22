# CustomCNN Baseline Model Architecture

## 1. Overview & Architectural Design
The `CustomCNN` baseline is a 4-stage convolutional neural network designed specifically for the 5-class sugarcane leaf disease classification task. It establishes a reference performance benchmark against which transfer-learning models (e.g., ResNet-50, EfficientNet-B0, MobileNetV3) will be evaluated in subsequent phases.

### Design Principles:
1. **Hierarchical Feature Extraction**: 4 convolutional blocks extract progressively complex spatial features, moving from low-level edges/textures (32 channels) to mid-level lesion borders (64–128 channels) and high-level disease symptom patterns (256 channels).
2. **Batch Normalization**: Placed after every convolution and the intermediate dense layer to accelerate convergence and reduce internal covariate shift.
3. **Progressive Spatial Downsampling**: MaxPool2d layers with stride 2 downsample resolution from $224 \times 224 \to 112 \to 56 \to 28 \to 14$.
4. **Regularization via Dropout**: 2D spatial dropout and dense dropout ($p=0.4$) prevent co-adaptation of features and mitigate overfitting on the training set.
5. **Adaptive Global Average Pooling**: Collapses spatial dimensions ($14 \times 14 \to 1 \times 1$) into a fixed 256-dimensional vector, drastically reducing parameters compared to standard flattening and making the network invariant to small spatial shifts.
6. **Logits Output**: Raw unnormalized logits are produced for compatibility with PyTorch's `nn.CrossEntropyLoss` (combining LogSoftmax and NLLLoss).

---

## 2. Layer-by-Layer Architecture

| Stage | Layer Type | Kernel / Stride / Pad | Input Shape | Output Shape | Parameters |
| :--- | :--- | :---: | :---: | :---: | :---: |
| **Input** | `Image Tensor (RGB)` | - | - | `(3, 224, 224)` | 0 |
| **Block 1** | `Conv2d` | $3 \times 3, s=1, p=1$ | `(3, 224, 224)` | `(32, 224, 224)` | 864 |
| | `BatchNorm2d` + `ReLU` | - | `(32, 224, 224)` | `(32, 224, 224)` | 64 |
| | `Conv2d` | $3 \times 3, s=1, p=1$ | `(32, 224, 224)` | `(32, 224, 224)` | 9,216 |
| | `BatchNorm2d` + `ReLU` | - | `(32, 224, 224)` | `(32, 224, 224)` | 64 |
| | `MaxPool2d` + `Dropout2d(0.10)` | $2 \times 2, s=2$ | `(32, 224, 224)` | `(32, 112, 112)` | 0 |
| **Block 2** | `Conv2d` | $3 \times 3, s=1, p=1$ | `(32, 112, 112)` | `(64, 112, 112)` | 18,432 |
| | `BatchNorm2d` + `ReLU` | - | `(64, 112, 112)` | `(64, 112, 112)` | 128 |
| | `Conv2d` | $3 \times 3, s=1, p=1$ | `(64, 112, 112)` | `(64, 112, 112)` | 36,864 |
| | `BatchNorm2d` + `ReLU` | - | `(64, 112, 112)` | `(64, 112, 112)` | 128 |
| | `MaxPool2d` + `Dropout2d(0.15)` | $2 \times 2, s=2$ | `(64, 112, 112)` | `(64, 56, 56)` | 0 |
| **Block 3** | `Conv2d` | $3 \times 3, s=1, p=1$ | `(64, 56, 56)` | `(128, 56, 56)` | 73,728 |
| | `BatchNorm2d` + `ReLU` | - | `(128, 56, 56)` | `(128, 56, 56)` | 256 |
| | `Conv2d` | $3 \times 3, s=1, p=1$ | `(128, 56, 56)` | `(128, 56, 56)` | 147,456 |
| | `BatchNorm2d` + `ReLU` | - | `(128, 56, 56)` | `(128, 56, 56)` | 256 |
| | `MaxPool2d` + `Dropout2d(0.20)` | $2 \times 2, s=2$ | `(128, 56, 56)` | `(128, 28, 28)` | 0 |
| **Block 4** | `Conv2d` | $3 \times 3, s=1, p=1$ | `(128, 28, 28)` | `(256, 28, 28)` | 294,912 |
| | `BatchNorm2d` + `ReLU` | - | `(256, 28, 28)` | `(256, 28, 28)` | 512 |
| | `Conv2d` | $3 \times 3, s=1, p=1$ | `(256, 28, 28)` | `(256, 28, 28)` | 589,824 |
| | `BatchNorm2d` + `ReLU` | - | `(256, 28, 28)` | `(256, 28, 28)` | 512 |
| | `MaxPool2d` + `Dropout2d(0.25)` | $2 \times 2, s=2$ | `(256, 28, 28)` | `(256, 14, 14)` | 0 |
| **Pooling** | `AdaptiveAvgPool2d` | $(1, 1)$ | `(256, 14, 14)` | `(256, 1, 1)` | 0 |
| **Head** | `Flatten` | - | `(256, 1, 1)` | `(256)` | 0 |
| | `Linear` | - | `(256)` | `(128)` | 32,768 |
| | `BatchNorm1d` + `ReLU` | - | `(128)` | `(128)` | 256 |
| | `Dropout(0.40)` | - | `(128)` | `(128)` | 0 |
| | `Linear (Classifier)` | - | `(128)` | `(5)` | 645 |

---

## 3. Parameter Statistics
- **Total Parameters**: **1,206,885**
- **Trainable Parameters**: **1,206,885** (100%)
- **Non-Trainable Parameters**: **0**
- **Model Size (FP32)**: ~**4.6 MB**
