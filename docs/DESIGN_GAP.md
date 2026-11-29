# Feature Status

| FEATURE | Works | Demo | Missing |
|---|---:|---:|---:|
| Registration, login, demo OTP and password change |  | ✓ |  |
| Patient profile and language/settings |  | ✓ |  |
| Doctors, booking, appointments and feedback |  | ✓ |  |
| Medicine catalog search and availability |  | ✓ |  |
| Nearby pharmacies and pharmacy stock updates |  | ✓ |  |
| Medicine orders and payment history |  | ✓ |  |
| Health records |  | ✓ |  |
| SOS alerts |  | ✓ |  |
| Blood requests and donor actions |  | ✓ |  |
| Notifications and per-user read state |  | ✓ |  |
| Symptom triage |  | ✓ |  |
| Mock WhatsApp webhook |  | ✓ |  |
| Barcode lookup and prescription parsing |  | ✓ |  |
| Waiting room and video call |  | ✓ |  |
| Live OTP delivery, external messaging and real video |  |  | ✓ |
| Real-money payments and clinical prescription OCR |  |  | ✓ |

Demo flows use sample data; payment, OTP, messaging and video have no external
delivery or real transaction. Symptom triage is not a diagnosis. SOS retains
the Call 999 action.

The API smoke audit against the local PostgreSQL database completed with
24 PASS and 0 FAIL, including the temporary-account cleanup. Run
`python scripts/feature_smoke.py` from `backend/` against a running API and
migrated database to repeat the check.
