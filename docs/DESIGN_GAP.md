# Feature Status

| FEATURE | Works | Demo | Missing |
|---|---:|---:|---:|
| Registration, login, demo OTP and password change |  | ✓ |  |
| Patient profile and language/settings |  | ✓ |  |
| Doctors, booking, appointments and feedback |  | ✓ |  |
| Medicine catalog search and availability |  | ✓ |  |
| Nearby pharmacies and pharmacy stock updates |  | ✓ |  |
| Pharmacy owner dashboard, daily counters, pharmacy profile/opening hours/location and owner-scoped stock controls |  | ✓ |  |
| Patient medicine orders addressed to a pharmacy, owner status actions and patient notification |  | ✓ |  |
| Incoming SOS and blood request acceptance for pharmacy owners |  | ✓ |  |
| Doctor daily slots, conflict-safe booking and doctor feedback |  | ✓ |  |
| Medicine orders and payment history |  | ✓ |  |
| Health records, family members and medicine reminders |  | ✓ |  |
| Prescription image selection and confirmed-name pharmacy lookup |  | ✓ |  |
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
delivery or real transaction. Public registration creates Patient accounts;
Doctor and Pharmacy accounts are provisioned by an administrator, and the
login role choice must match the server-assigned role. Pharmacy profile,
opening hours and location are saved to the pharmacy record; nearby patient
maps use its saved coordinates. Pharmacy stock and order actions are restricted
to the pharmacy assigned to the signed-in pharmacy account. Order status
changes are reflected in the patient's Orders list and create a patient
notification. Symptom triage
is not a diagnosis. SOS retains
the Call 999 action. Global search queries sample catalog data in a single API
request and stores recent terms locally. Location-aware maps use the device
position when permission is granted; denial or disabled location uses an
explicitly labelled Sample location. Availability refreshes every 15 seconds
and SOS responses every 5 seconds; both timers are disposed with their screens.
Booking, SOS acceptance and stock-availability notifications are persisted for
the affected user. These are demo events; no external notification delivery is
claimed. Pharmacy dashboard views, search results and notified SOS requests
increment per-pharmacy daily counters; owner stock and request actions are
restricted to the pharmacy assigned to the signed-in pharmacy account. Doctor
slots are persisted per day and locked during booking so an already-booked slot
returns a conflict; feedback is displayed on the doctor profile. Family members
are scoped to their user, and Morning/Noon/Night medicine reminders are stored
on the user's medicine records. Prescription images remain local; the editable
medicine list is demo-parsed text and is never represented as OCR.

The API smoke audit against the local PostgreSQL database completed with
24 PASS and 0 FAIL, including the temporary-account cleanup. Run
`python scripts/feature_smoke.py` from `backend/` against a running API and
migrated database to repeat the check.
