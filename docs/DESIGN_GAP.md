# Design Gap Audit

| Design screen | Status | Honest change vs design |
|---|---|---|
| Login | Done | Uses demo/auth flow; removed unverified compliance claims. |
| OTP | Mock | OTP demo remains a local prototype screen and does not claim identity verification. |
| Home | Done | Bengali-first layout, generic greeting, dengue/demo health alert, 6 services, nearby doctors and pharmacies labeled sample data. |
| Medicine search+map | Partly | Medicine search and nearby pharmacy APIs exist; map layout is not complete. |
| Medicine details | Partly | Existing medicine API exists but no dedicated rich details layout. |
| Scanner | Done | Existing scanner uses honest catalog/risk labels. |
| Scan result | Done | Existing result labels avoid genuine/percentage claims. |
| Prescription scan | Mock | Demo confirmation screen exists; no clinical extraction backend. |
| Symptom checker | Done | Triage-only, no diagnosis or disease percentage. |
| Find doctor | Done | PostgreSQL-backed sample doctor API, specialty chips, fee/distance sorting and booking. |
| Doctor profile+booking | Done | Date strip, time slots, consultation chips, persisted PostgreSQL booking and demo checkout. |
| Appointments | Done | Persisted upcoming/cancelled records, tabs and cancel action isolated by user. |
| Doctor feedback | Done | Rating/comment endpoint and mobile feedback screen persist per user. |
| Checkout | Done | Demo-only checkout; no real credential collection and no real payment. |
| Payment success | Done | Demo success layout; no real-money or bank claims. |
| Payment history | Missing | No payment-history screen. |
| Medicine order | Missing | Cart/order screen is absent. |
| SOS | Done | Existing home SOS keeps the Call 999 action; no fake alert counts. |
| Blood request | Missing | No blood-request backend or screen. |
| Profile | Partly | Settings/navigation includes profile-related entry points, but no complete profile hub. |
| Edit profile | Missing | No edit-profile screen. |
| Settings | Done | Existing settings screen provides language/theme-related prototype controls. |
| Language | Mock | Bengali/English labels exist; full app localization is incomplete. |
| Health records | Partly | Existing screen is present and user-entered data remains required. |
| Notifications | Done | Appointment and health-alert filters backed by sample demo API. |
| Waiting room | Missing | No waiting-room backend or screen. |
| Video call | Missing | No video-call integration. |
| Pharmacy stock dashboard | Partly | Pharmacy inventory screen exists for prototype inventory data. |
| Offline/error states | Partly | Existing loading/empty/error patterns are reused; full offline cache is not implemented. |

## Batch 2 implementation status

| Area | Status | Backend/mobile change |
|---|---|---|
| Authentication | Done | Existing login/register APIs, JWT storage, demo OTP API, password change and `/auth/me` role response. |
| Profile | Done | PostgreSQL profile table and view/edit screen. |
| Settings | Done | PostgreSQL language and notification settings with persisted mobile controls. |
| Health records | Done | Per-user PostgreSQL records, add/delete and medicine morning/noon/night updates. |
| Medicine orders | Done | PostgreSQL order history and demo checkout from medicine search. |
| SOS | Done | Database SOS alerts, nearby sample pharmacy notifications and 5-second mobile polling. |
| Blood requests | Done | Per-user PostgreSQL blood-request form and status list. |
| Pharmacy owner | Partly | Existing role and inventory APIs remain; role-gated stock updates are enforced. |
| Authorization | Done | User-owned profile, records, appointments, orders, SOS and blood data are filtered by current JWT user. |
| Offline/error states | Done | Shared reusable loading, empty and server-error widget used on list surfaces. |
