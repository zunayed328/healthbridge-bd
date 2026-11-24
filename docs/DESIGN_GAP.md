# Design Gap Audit

| Design screen | Status | Honest change vs design |
|---|---|---|
| Login | Done | Uses demo/auth flow; removed unverified compliance claims. |
| OTP | Mock | OTP demo remains a local prototype screen and does not claim identity verification. |
| Home | Done | Bengali-first layout, generic greeting, demo health notice and 6 services. Removed fixed doctor profiles, hardcoded address and notification count; pharmacy/location labels identify sample data. |
| Medicine search+map | Partly | Medicine search and nearby pharmacy APIs exist; map layout is not complete. |
| Medicine details | Partly | Existing medicine API exists but no dedicated rich details layout. |
| Scanner | Done | Existing scanner uses honest catalog/risk labels. |
| Scan result | Done | Existing result labels avoid genuine/percentage claims. |
| Prescription scan | Mock | Demo confirmation screen exists; no clinical extraction backend. |
| Symptom checker | Done | Triage-only, no diagnosis or disease percentage. |
| Find doctor | Done | PostgreSQL-backed sample doctor API, specialty chips, fee/distance sorting and booking; marked sample data. |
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
| Settings | Done | Existing profile and settings screen persists language, notifications, profile fields and password changes. |
| Language | Mock | Bengali/English labels exist; full app localization is incomplete. |
| Health records | Done | User-owned records screen with add/delete and medicine reminders; user-entered data remains required. |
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

## Batch 3 implementation status

| Screen / shared area | Status | Update |
|---|---|---|
| Home | Done | Removed hardcoded doctor cards, fixed location and inactive notification badge; sample information is labeled. |
| Find Doctor | Done | Kept API-backed search, specialty chips, sorting and booking; smoke-tested with a mocked service. |
| Appointments | Done | Existing persisted appointment tabs and actions retained; smoke-tested with a mocked service. |
| Health records | Done | Existing user-owned records retained; smoke-tested with a mocked service. |
| Settings / Profile | Done | Existing profile/settings persistence retained; smoke-tested with mocked services. |
| Main navigation | Done | Shared five-tab navigation is Home, Doctors, Medicine, Records and Profile. |
| Shared theme | Done | Shared palette, Bengali-first font, card styling and common theme radii are configured in `mobile/lib/shared/theme`. |
| Other design screens | Existing status | Existing feature implementations and truthful labels are retained; screens without backend support (including payment history and a medicine availability map) remain explicitly incomplete. |
