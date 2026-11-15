# HealthBridge BD

## বাংলা সারাংশ

HealthBridge BD বাংলাদেশের জন্য একটি Bengali healthcare intelligence capstone prototype।  
এটি medicine availability, triage guidance, package-risk information এবং privacy-preserving research দেখায়।  
এটি medical device নয় এবং real DGDA/BMDC verification প্রদান করে না।

## What this project is

HealthBridge BD is a BUBT BSc CSE capstone prototype for Bengali healthcare information and research demonstrations. It explores medicine availability, pharmacy discovery, evidence-aware package-risk assessment, symptom triage, prescription review, and federated-learning simulation. It is **not a medical device**, does not replace a clinician, and does **not** provide real DGDA or BMDC verification.

## Technology stack

- **Mobile:** Flutter, Dart, `flutter_map`, `mobile_scanner`
- **Backend:** FastAPI, SQLAlchemy, Alembic, PostgreSQL/PostGIS, Redis
- **Admin:** Next.js, React
- **ML:** Python, scikit-learn, Flower federated-learning simulation

### Folder map

| Folder | Purpose |
|---|---|
| `mobile/` | Flutter patient-facing app |
| `backend/` | FastAPI API, database models, migrations, and tests |
| `web/` | Next.js admin dashboard |
| `ml/` | DS-1 dataset, experiments, and evaluation artifacts |
| `docs/` | Design and demonstration documentation |

## Setup and run

Use placeholders for local secrets and credentials. Do not commit `.env` files.

### 1. Start PostgreSQL and Redis

```powershell
docker compose up -d postgres redis
```

### 2. Run the backend

```powershell
cd backend
.\venv\Scripts\activate
$env:CORS_ORIGINS = "http://localhost:3000,http://localhost:5000"
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

For local configuration, use placeholders such as `POSTGRES_PASSWORD=<your-local-password>` and `JWT_SECRET=<your-local-secret>` in an untracked environment file. `CORS_ORIGINS` must include `http://localhost:5000` when the admin app is served there.

### 3. Run the Flutter app

```powershell
cd mobile
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8000/api/v1
```

### 4. Run the web admin

```powershell
cd web
npm install
npm run dev -- --port 5000
```

Open `http://localhost:5000`. Use an administrator account created in the local demo environment; never put a real password or token in source control.

## Feature status

| Feature | Status | Honest scope |
|---|---|---|
| Medicine search + pharmacy map | Working | API-backed prototype with sample/demo records |
| Medicine availability | Working | Read-only stock lookup for sample pharmacy records |
| Barcode scanner (camera + manual) | Working | Camera flow plus manual fallback; package status remains unproven |
| Mock WhatsApp webhook | Mock | Local API simulation; no WhatsApp or Twilio integration |
| Prescription OCR demo (human confirmation) | Demo | Text-based demo parser; every item needs human confirmation |
| Admin dashboard | Working | Protected research dashboard showing sample data |
| Federated learning demo | Demo | Three simulated nodes using synthetic DS-1 data |

## Honesty and limitations

- All seeded and displayed example records are **Sample data**.
- DS-1 contains 100 synthetic examples; it is not real clinical data.
- Federated metrics are **NOT real-world model accuracy**.
- Prescription extraction is a demo and requires human confirmation before use.
- The symptom checker provides a triage level, red flags, and a disclaimer; it does not provide diagnosis percentages or disease probability bars.
- A barcode or catalog match does not prove package authenticity. Scanner results are risk/information categories, not laboratory confirmation.
- This repository is a **BUBT capstone prototype**.
