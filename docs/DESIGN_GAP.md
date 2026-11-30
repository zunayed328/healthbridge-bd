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
| Per-user notifications, unread badge and read state | ✓ |  |  |
| Global search and recent searches across providers, medicines and pharmacies |  | ✓ |  |
| Device location maps and distance-sorted nearby results | ✓ |  |  |
| Stock-availability notification requests |  | ✓ |  |
| Symptom triage |  | ✓ |  |
| Mock WhatsApp webhook |  | ✓ |  |
| Barcode lookup and prescription parsing |  | ✓ |  |
| Waiting room and video call |  | ✓ |  |
| Live OTP delivery, external messaging and real video |  |  | ✓ |
| Real-money payments and clinical prescription OCR |  |  | ✓ |

Demo flows use sample data; payment, OTP, messaging and video have no external
delivery or real transaction. Symptom triage is not a diagnosis. SOS retains
the Call 999 action. Global search queries sample catalog data in a single API
request and stores recent terms locally. Location-aware maps use the device
position when permission is granted; denial or disabled location uses an
explicitly labelled Sample location. Availability refreshes every 15 seconds
and SOS responses every 5 seconds; both timers are disposed with their screens.
Booking, SOS acceptance and stock-availability notifications are persisted for
the affected user. These are demo events; no external notification delivery is
claimed.

The API smoke audit against the local PostgreSQL database completed with
24 PASS and 0 FAIL, including the temporary-account cleanup. Run
`python scripts/feature_smoke.py` from `backend/` against a running API and
migrated database to repeat the check.
