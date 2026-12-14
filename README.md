# HealthBridge BD

## বাংলা সারাংশ

HealthBridge BD বাংলাদেশের জন্য একটি Bengali healthcare information capstone prototype।

এটি medicine availability, triage guidance, package-risk information এবং research demonstrations দেখায়।

এটি চিকিৎসকের পরামর্শ বা জরুরি সেবার বিকল্প নয়।

## What this project is

HealthBridge BD is a BUBT BSc CSE capstone prototype for Bengali healthcare information and research demonstrations. It explores medicine availability, pharmacy discovery, package-risk information, symptom triage, prescription review, and federated-learning simulation. It is not a substitute for a clinician or emergency service.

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

Optional backend integrations are configured only through environment variables:
`GEMINI_API_KEY` enables Gemini health-information replies (the default model is
`gemini-3.8-flash`; override with `GEMINI_MODEL` if needed);
`SSLCOMMERZ_STORE_ID` and `SSLCOMMERZ_STORE_PASSWD` enable SSLCommerz checkout;
`SSLCOMMERZ_IS_SANDBOX=true` selects the provider sandbox; and `PUBLIC_API_URL`
must be the externally reachable HTTPS API origin for provider callbacks. Without
SSLCommerz credentials, checkout uses a clearly labeled local sandbox simulation.
Live charges are blocked for sample-doctor appointments and require an
admin-verified partner pharmacy for orders. Never commit credentials.

### 3. Run the Flutter app

```powershell
cd mobile
flutter pub get
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8000/api/v1
```

For an Android emulator, use the same command with `-d android`; the app uses the emulator's local host address by default. On a physical device, provide a reachable development API URL with `--dart-define=API_BASE_URL=...`.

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
| Bengali/English interface and dark mode | Works | Language and theme preferences are saved on this device |
| Medicine search, pharmacy discovery, and availability | Works | Prototype API flow backed by sample records; stock is not a reservation |
| Global search, notifications, doctor slots, and booking | Works | Implemented prototype flows; records and availability depend on the local backend |
| Pharmacy owner dashboard, family records, and reminders | Works | Role-scoped prototype features backed by the local API/database |
| AI health assistant | Prototype | Rule-based fallback is non-diagnostic; optional Gemini receives the submitted message when configured |
| Doctor onboarding and e-prescriptions | Prototype | Registration is self-reported and requires internal admin review; this is not an official BMDC verification |
| API connection banner | Works | Appears after a network-level API failure and retries the API health endpoint |
| SSLCommerz checkout | Prototype | Built-in checkout is labeled **Sandbox - demo, no real money**; configured live checkout can charge real money and is gated to admin-verified partner pharmacies |
| Payment history and monthly CSV export | Demo | History rows remain demo entries; the CSV is a browser download and is not a ledger of SSLCommerz transactions |
| Barcode scanner | Demo | Camera/manual catalog flow; a match does not establish package authenticity |
| Prescription image and parsed list | Demo | Image preview plus manually entered demo text; there is no OCR and every item requires confirmation |
| Symptom checker | Demo | Triage guidance only; it does not diagnose or provide disease probabilities |
| Mock WhatsApp webhook | Demo | Local API simulation only; no external messaging service is connected |
| Admin dashboard | Demo | Local research dashboard with sample data |
| Federated-learning simulation | Demo | Three simulated nodes using synthetic DS-1 data |
| Live production inventory, real doctor booking, OCR, and clinical validation | Future | Not implemented or claimed by this prototype |

## Honesty and limitations

- All seeded and displayed example records are **Sample data**.
- DS-1 contains 100 synthetic examples; it is not real clinical data.
- Federated metrics are **NOT real-world model accuracy**.
- Prescription text parsing is a demo, not OCR, and requires human confirmation before lookup.
- The symptom checker provides a triage level, red flags, and a disclaimer; it does not provide diagnosis percentages or disease probability bars.
- A barcode or catalog match does not prove package authenticity. Scanner results are informational categories, not laboratory confirmation.
- The built-in payment simulation is **Sandbox - demo, no real money**. If SSLCommerz live credentials are configured, eligible verified-pharmacy orders may charge real money; this prototype does not provide production financial reconciliation or refunds.
- Gemini chat messages leave the backend for Google's Gemini service when `GEMINI_API_KEY` is configured. Do not submit identifiable health information unless the deployment has appropriate consent and privacy controls.
- The app requires a reachable local API for API-backed features. A connectivity banner offers a health-check retry when the API cannot be reached.
- This repository is a **BUBT capstone prototype**.
