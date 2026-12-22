# CaneVision AI — Automated Sugarcane Leaf Disease Classification

An end-to-end **Deep Learning, FastAPI, PostgreSQL, Clerk Auth, and Flutter** mobile & web platform for diagnosing sugarcane leaf diseases with **Grad-CAM** visual explainability.

---

## Repository Structure

```text
Automated_SugarCane_leaf_Dieases/
├── mobile_application/                   # Flutter mobile app (Android & iOS)
│   ├── lib/
│   │   ├── main.dart                     # ClerkAuth + AuthRootGate (Splash -> Auth -> MainShell)
│   │   ├── config/clerk_config.dart      # Clerk Application ID & Publishable Key config
│   │   ├── services/
│   │   │   ├── auth_service.dart         # Clerk Email OTP sign-in/sign-up & JWT tokens
│   │   │   └── api_service.dart          # Authenticated FastAPI client + local scan image cache
│   │   ├── state/auth_controller.dart    # Centralized auth state & resend cooldown
│   │   ├── utils/leaf_image_analyzer.dart# On-device foliage check for non-leaf OOD rejection
│   │   ├── widgets/otp_code_input.dart   # Animated 6-digit OTP input
│   │   └── screens/                      # Splash, Auth, Home, Scan, Review, Analyze, Result, History
│   └── android/ & ios/                   # Native permissions (Camera, Storage/Photos, Internet)
│
└── Sugarcane-Leaf-Disease-Classification/ # FastAPI Backend, PyTorch ML & React Web UI
    ├── api/
    │   ├── main.py                       # FastAPI endpoints (/health, /predict, /predictions)
    │   ├── auth.py                       # Clerk RS256 JWKS JWT verification
    │   ├── database.py                   # SQLAlchemy PostgreSQL connection manager
    │   ├── models.py                     # Prediction ORM model (scoped by clerk_user_id)
    │   └── schemas.py                    # Pydantic request/response schemas
    ├── ml/                               # CustomCNN & ResNet50 training, evaluation, Grad-CAM
    ├── models/                           # Trained .pth checkpoints & final_model.json
    ├── reports/                          # Evaluation metrics, confusion matrices & research report
    └── src/                              # React + Vite web dashboard
```

---

## Key Features

1. **5-Class Sugarcane Disease Classification (ResNet50 — 92.80% Test Accuracy)**
   * **Healthy**, **Mosaic**, **Red Rot**, **Rust**, and **Yellow Disease**.
2. **Grad-CAM Visual Explainability**
   * Generates lesion saliency overlays (`Original` vs. `AI heatmap`) returned as base64 PNGs.
3. **Out-of-Distribution (OOD) Non-Leaf Guard**
   * On-device foliage analysis + confidence/margin check flags non-leaf objects without showing misleading disease percentages.
4. **Passwordless Clerk Email OTP Authentication**
   * Sign-up, sign-in, 6-digit Email OTP verification, session persistence, and logout.
   * FastAPI cryptographically verifies Clerk Bearer JWTs via JWKS (`api/auth.py`) and isolates prediction history per `clerk_user_id`.
5. **Live Camera, Gallery & Scan History**
   * Runtime camera/photo permissions, live reticle viewfinder, and PostgreSQL-backed scan history displaying the actual scanned leaf thumbnails.

---

## Local Setup

### 1. FastAPI Backend (`Sugarcane-Leaf-Disease-Classification/`)
```powershell
cd Sugarcane-Leaf-Disease-Classification
python -m venv venv
.\venv\Scripts\python.exe -m pip install -r requirements.txt
```

Create a `.env` file in `Sugarcane-Leaf-Disease-Classification/`:
```env
DATABASE_URL=postgresql://postgres:<PASSWORD>@localhost:5432/sugarcane_disease_db
CLERK_PUBLISHABLE_KEY=pk_test_...
```

Start the API server:
```powershell
.\venv\Scripts\python.exe -m uvicorn api.main:app --host 0.0.0.0 --port 8000
```

### 2. Flutter Mobile App (`mobile_application/`)
```powershell
cd mobile_application
flutter pub get
flutter run --dart-define=CLERK_PUBLISHABLE_KEY=pk_test_...
```

* **USB Phone Testing:** Run `adb reverse tcp:8000 tcp:8000` and set **History → Server URL** to `http://127.0.0.1:8000`.
* **Wi-Fi Testing:** Set **History → Server URL** to `http://<YOUR_PC_IP>:8000`.

---

## Deploying Backend on Render

* **Root Directory:** `Sugarcane-Leaf-Disease-Classification`
* **Build Command:** `pip install -r requirements.txt`
* **Start Command:** `uvicorn api.main:app --host 0.0.0.0 --port $PORT`
* **Environment Variables:**
  * `DATABASE_URL` — Render PostgreSQL connection URL
  * `CLERK_PUBLISHABLE_KEY` — Your Clerk Publishable Key (`pk_test_...` or `pk_live_...`)

---

## Testing
```powershell
# Flutter unit & widget tests
cd mobile_application
flutter analyze --no-pub
flutter test --no-pub

# FastAPI Clerk JWT & isolation tests
cd ..\Sugarcane-Leaf-Disease-Classification
.\venv\Scripts\python.exe -m pytest api/test_clerk_auth.py -v
```
