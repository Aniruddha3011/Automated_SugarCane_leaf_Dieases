# Comprehensive Project Research Report: Deep Learning Framework for Sugarcane Leaf Disease Classification

**Date**: August 2026  
**Project**: B.Tech Major Project  
**Task**: 5-Class Supervised Sugarcane Leaf Disease Classification & Explainability  

---

## 1. Executive Summary

This research project designs, implements, benchmarks, and deploys an end-to-end Deep Learning system for automated sugarcane leaf disease diagnosis with model explainability (Grad-CAM). The framework was adapted and evaluated on the real Kaggle Sugarcane Leaf Disease Dataset across 5 distinct classes: **Healthy**, **Mosaic**, **Red Rot**, **Rust**, and **Yellow Disease**.

A rigorous benchmarking study was conducted between a **Custom 4-Stage Convolutional Neural Network (Baseline)** and a **Deep Transfer Learning Model (ResNet50 with Pretrained ImageNet Weights)**.

### Benchmark Summary

| Model Architecture | Total Parameters | Trainable Parameters | Checkpoint Size | Test Accuracy | Weighted Precision | Weighted Recall | Weighted F1 | Macro F1 |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **Custom CNN (Baseline)** | 1,206,885 | 1,206,885 | 4.63 MB | 87.90% | 0.8858 | 0.8790 | 0.8742 | 0.8651 |
| **ResNet50 (Transfer Learning)** | **23,518,277** | **14,974,981** (Stage 2) | **89.72 MB** | **92.80%** | **0.9300** | **0.9280** | **0.9285** | **0.9263** |
| **Performance Delta ($\Delta$)** | $+22.3\text{M}$ | $+13.8\text{M}$ | $+85.1\text{ MB}$ | **$+4.90\%$** | **$+0.0442$** | **$+0.0490$** | **$+0.0543$** | **$+0.0612$** |

**Winning Model**: **ResNet50** was selected as the final production model due to its superior generalization across all disease classes, boosting Mosaic detection F1-score from $0.6596 \to 0.8814$ (+22.18%).

---

## 2. Dataset Pipeline & Integrity Verification

- **Source Dataset**: Real Kaggle Sugarcane Leaf Disease Dataset (2,521 total images).
- **Exact Duplicate Filtering**: An MD5-based cryptographic duplicate detector identified and pruned 210 exact duplicate images, yielding **2,311 clean unique images**.
- **Split Protocol**: 70% Train (1,617), 15% Validation (347), 15% Test (347) with class-stratified sampling and strict data leakage prevention.

### Final Dataset Partitioning

| Class Name | Label Index | Train Split (70%) | Validation Split (15%) | Test Split (15%) | Total Unique Images |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **Healthy** | 0 | 333 | 71 | 72 | 476 |
| **Mosaic** | 1 | 263 | 57 | 56 | 376 |
| **Red Rot** | 2 | 362 | 78 | 78 | 518 |
| **Rust** | 3 | 313 | 67 | 67 | 447 |
| **Yellow Disease** | 4 | 346 | 74 | 74 | 494 |
| **Total** | — | **1,617** | **347** | **347** | **2,311** |

---

## 3. ResNet50 Test Set Evaluation Breakdown

Evaluated on 347 unseen test images:

| Disease Class | Precision | Recall | F1-Score | Support (Ground Truth) |
| :--- | :---: | :---: | :---: | :---: |
| **Healthy** | 0.9286 | 0.9028 | 0.9155 | 72 |
| **Mosaic** | 0.8387 | 0.9286 | 0.8814 | 56 |
| **Red Rot** | 0.9737 | 0.9487 | 0.9610 | 78 |
| **Rust** | 0.9692 | 0.9403 | 0.9545 | 67 |
| **Yellow Disease** | 0.9189 | 0.9189 | 0.9189 | 74 |
| **Weighted Average** | **0.9300** | **0.9280** | **0.9285** | **347** |
| **Macro Average** | **0.9258** | **0.9279** | **0.9263** | **347** |

---

## 4. Grad-CAM Model Explainability

To guarantee trust and transparency in agronomic decision-making, Gradient-weighted Class Activation Mapping (**Grad-CAM**) is integrated directly into the inference pipeline. 

- **Target Layer**: `layer4[-1]` (ResNet50) / `block4` (Custom CNN).
- **Mechanism**: Calculates the gradient of the predicted class score with respect to convolutional feature maps, highlighting the specific pathological regions (chlorotic striations for Mosaic, fungal pustules for Rust, dark necrotic margins for Red Rot).
- **Output Gallery**: Saved to `reports/explainability/gradcam_examples.png`.

---

## 5. End-to-End System Architecture

```
[Sugarcane Leaf Image]
       │
       ▼
[Interactive Web UI] ──(HTTP POST multipart)──► [FastAPI Backend]
                                                       │
                                        ┌──────────────┴──────────────┐
                                        ▼                             ▼
                            [SugarcanePredictor]             [PostgreSQL / SQLite]
                            (ResNet50 Inference)             (Audit & Telemetry DB)
                                        │                             ▲
                                        ▼                             │
                             [Grad-CAM Saliency] ─────────────────────┘
                                        │
                                        ▼
                                [JSON Response]
                          (Class, Conf %, Grad-CAM)
```

### Verified API Endpoints

1. `GET /`: Serves the responsive web interface.
2. `GET /health`: Returns service health and active model metadata.
3. `POST /predict?explain=true`: Uploads leaf specimen, executes inference, generates Grad-CAM heatmap, and saves audit record.
4. `GET /predictions`: Fetches persisted database prediction history.
5. `GET /predictions/{id}`: Retrieves single prediction details.

---

## 6. How to Launch & Demonstrate the System

### Step 1: Start the FastAPI Server
```powershell
.\venv\Scripts\python.exe -m uvicorn api.main:app --host 127.0.0.1 --port 8000 --reload
```

### Step 2: Open the Web UI
Open your browser and navigate to:
```text
http://127.0.0.1:8000
```
Drag and drop any test image from `dataset/test/` to perform real-time disease diagnosis with Grad-CAM visual explanation and database persistence!
