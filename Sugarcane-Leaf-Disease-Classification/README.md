# Deep Learning Framework for Sugarcane Leaf Disease Classification

[![Python](https://img.shields.io/badge/Python-3.11-blue.svg)](https://python.org)
[![PyTorch](https://img.shields.io/badge/PyTorch-2.0+-ee4c2c.svg)](https://pytorch.org)
[![FastAPI](https://img.shields.io/badge/FastAPI-0.100+-009688.svg)](https://fastapi.tiangolo.com)
[![PostgreSQL](https://img.shields.io/badge/PostgreSQL-18.0+-336791.svg)](https://www.postgresql.org)
[![Status](https://img.shields.io/badge/Status-Completed-success.svg)]()

An end-to-end Deep Learning research system and web platform for automated sugarcane leaf disease diagnosis, featuring comparative benchmarking (Custom CNN vs Pretrained ResNet50), Grad-CAM model explainability, a FastAPI REST service, and PostgreSQL database telemetry.

---

## 🔬 Dataset Overview (5 Classes)

The system classifies sugarcane leaves into 5 distinct agronomic categories from the Kaggle dataset:
1. **Healthy** (0)
2. **Mosaic** (1)
3. **Red Rot** (2)
4. **Rust** (3)
5. **Yellow Disease** (4)

### Data Splitting & Leakage Prevention
- **Raw Images**: 2,521
- **Exact Duplicate Pruning**: 210 redundant duplicates removed via MD5 hashing
- **Clean Unique Images**: **2,311**
- **Stratified Partitioning**: 70% Train (1,617) | 15% Validation (347) | 15% Test (347)

---

## 📊 Benchmark Results

| Model Architecture | Parameters | Checkpoint Size | Test Accuracy | Weighted Precision | Weighted Recall | Weighted F1-Score | Macro F1-Score |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **Custom CNN (Baseline)** | 1.21 M | 4.63 MB | 87.90% | 0.8858 | 0.8790 | 0.8742 | 0.8651 |
| **ResNet50 (Transfer Learning)** | **23.52 M** | **89.72 MB** | **92.80%** | **0.9300** | **0.9280** | **0.9285** | **0.9263** |

*Winning Production Model*: **ResNet50** selected in `models/final_model.json`.

---

## 🌟 Key Features

1. **Dual-Model Benchmark**: Custom 4-Stage CNN vs Two-Stage Fine-Tuned ResNet50.
2. **Grad-CAM Explainability**: Class Activation Mapping highlighting pathological leaf lesions.
3. **FastAPI Backend**: Low-latency REST API with `/predict`, `/health`, and `/predictions` history.
4. **PostgreSQL Database**: Dedicated relational persistence storing telemetry, diagnosis confidence, and model audit records.
5. **Interactive Dark-Mode UI**: Drag-and-drop image upload, confidence distribution gauge, Grad-CAM toggle, and live telemetry table.

---

## 🗄️ PostgreSQL Setup

### 1. Database Configuration
Ensure PostgreSQL is running locally on port 5432 and create the target database:

```sql
CREATE DATABASE sugarcane_disease_db;
```

### 2. Environment Configuration
Create or configure `.env` in the project root:

```env
DATABASE_URL=postgresql://postgres:<PASSWORD>@localhost:5432/sugarcane_disease_db
```
*(Note: If your password contains special characters like `@`, URL-encode it, e.g. `%40`)*

### 3. Verify Database Integration
Run the automated database test suite:

```powershell
.\venv\Scripts\python.exe -m api.test_database
```

---

## 🚀 Quickstart Guide

### 1. Install Dependencies
```powershell
.\venv\Scripts\python.exe -m pip install -r requirements.txt
```

### 2. Run API & Web Interface
```powershell
.\venv\Scripts\python.exe -m uvicorn api.main:app --host 127.0.0.1 --port 8000 --reload
```
Open **`http://127.0.0.1:8000`** in your web browser.

For Docker and cloud deployment, including the required PostgreSQL and Clerk
environment variables, see [DEPLOYMENT.md](DEPLOYMENT.md).

---

## 📁 Repository Structure

```text
├── api/
│   ├── main.py              # FastAPI application with prediction & Grad-CAM endpoints
│   ├── database.py          # SQLAlchemy PostgreSQL connection manager
│   ├── models.py            # Database schema for Prediction records
│   ├── schemas.py           # Pydantic request/response schemas
│   ├── test_api.py          # Automated API test suite
│   ├── test_database.py     # Automated PostgreSQL connection & CRUD test suite
│   └── static/              # Interactive Web UI (HTML, CSS, JS)
├── dataset/
│   ├── raw/                 # Raw Kaggle dataset (5 classes)
│   ├── train/               # Clean stratified training split (1617 images)
│   ├── validation/          # Clean stratified validation split (347 images)
│   └── test/                # Clean stratified test split (347 images)
├── ml/
│   ├── configs/             # YAML configurations
│   └── src/
│       ├── models/          # CustomCNN and ResNet50Classifier architectures
│       ├── dataset.py       # PyTorch Dataset and class weighting
│       ├── transforms.py    # Preprocessing and augmentation pipelines
│       ├── train.py         # Custom CNN training script
│       ├── train_resnet50.py# Two-Stage ResNet50 transfer learning engine
│       ├── evaluate.py      # Custom CNN test evaluation
│       ├── evaluate_resnet50.py # ResNet50 test evaluation
│       ├── compare_models.py# Model selection and comparison generator
│       ├── predict.py       # Unified singleton inference engine
│       └── gradcam.py       # Grad-CAM heatmap visualization
├── models/
│   ├── checkpoints/         # Saved .pth weights (best & final)
│   └── final_model.json     # Final model configuration
└── reports/
    ├── evaluation/          # Confusion matrices, classification reports, CSVs
    ├── explainability/      # Grad-CAM visual gallery
    ├── training/            # Loss and accuracy curves
    └── final_project_report.md # Comprehensive final research report
```
