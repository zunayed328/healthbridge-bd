# Design Gap Audit

| Design screen | Status | Honest change vs design |
|---|---|---|
| Login | Done | Uses demo/auth flow; removed unverified compliance claims. |
| OTP | Done | Six-digit OTP layout is explicitly demo-only and uses the existing auth API. |
| Home | Done | Bengali-first layout, generic greeting, demo health notice and 11 labeled services in a centered, constrained grid; Orders, payments, records, blood requests and appointments are reachable. |
| Medicine search+map | Done | Search results open a detail view with nearby pharmacy availability and an OpenStreetMap view when coordinates are supplied. |
| Medicine details | Done | Dedicated information/availability tabs show catalog fields and MRP; advice directs users to a doctor or pharmacist. |
| Scanner | Done | Existing scanner uses honest catalog/risk labels. |
| Scan result | Done | Existing result labels avoid genuine/percentage claims. |
| Prescription scan | Mock | Demo confirmation screen exists; no clinical extraction backend. |
| Symptom checker | Done | Triage-only, no diagnosis or disease percentage. |
| Find doctor | Done | PostgreSQL-backed sample doctor API, functional search and specialty chips, fee/distance sorting and booking; marked sample data. |
| Doctor profile+booking | Done | Profile summary, date strip, time slots and consultation chips retain the existing persisted booking flow. |
| Appointments | Done | Persisted upcoming/cancelled records, tabs and cancel action isolated by user. |
| Doctor feedback | Done | Rating/comment endpoint and mobile feedback screen persist per user. |
| Checkout | Done | Polished demo-only summary and checkout; no real credential collection or money movement. |
| Payment success | Done | Demo completion layout; no real-money or bank claims. |
| Payment history | Done | Groups authenticated demo orders and appointments by month; summary and retry/refund labels state DEMO and no money is moved. |
| Medicine order | Done | Existing order history and demo order API are available from Medicine search. |
| SOS | Done | Existing home SOS keeps the Call 999 action; no fake alert counts. |
| Blood request | Done | Requester profile contact is editable; hospital and units are captured. Donor acceptance stores the authenticated donor and exposes contact details only to request participants. |
| Profile | Done | Settings links to a separate profile editor and payment history. |
| Edit profile | Done | Dedicated profile form includes a privacy notice and explicit consent before save. |
| Settings | Done | Settings persist language and notifications; password changes use the existing auth API. Profile fields are edited on the separate profile screen. |
| Language | Done | Home toggle and Settings picker share one Bengali/English locale state, persist locally and update backend settings; main navigation and requested screen labels update immediately. |
| Health records | Done | User-owned records screen with add/delete and medicine reminders; user-entered data remains required. |
| Notifications | Done | Appointment and health-alert filters backed by sample demo API. |
| Waiting room | Done | Appointment action opens a local demo waiting room with appointment details, camera/sound controls, and an explicitly unavailable live queue. |
| Video call | Done | Local demo call has a timer and mute/camera/end controls; no real video is transmitted. |
| Pharmacy stock dashboard | Done | Inventory summary and stock filters use the existing inventory API and retain its role checks. |
| Offline/error states | Done | Shared retry panel identifies connection trouble, empty lists, and loading without claiming cached offline data exists; used on mobile list screens. |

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
| Pharmacy owner | Done | Pharmacy role opens a role-specific demo home and can browse the existing sample stock flow; role-gated stock updates remain unchanged. |
| Authorization | Done | User-owned profile, records, appointments, orders, SOS and blood data are filtered by current JWT user. |
| Offline/error states | Done | Shared reusable loading, empty and server-error widget used on list surfaces. |

## Batch 3 implementation status

| Screen / shared area | Status | Update |
|---|---|---|
| Home | Done | Removed hardcoded doctor cards, fixed location and inactive notification badge; sample information is labeled. |
| Find Doctor | Done | Kept API-backed search, specialty chips, sorting and booking; smoke-tested with a mocked service. |
| Appointments | Done | Persisted tabs retain cancel/feedback actions; upcoming appointments open the demo waiting room and completed appointments open feedback. |
| Health records | Done | Existing user-owned records retained; smoke-tested with a mocked service. |
| Settings / Profile | Done | Existing profile/settings persistence retained; smoke-tested with mocked services. |
| Main navigation | Done | Shared five-tab navigation is Home, Doctors, Medicine, Records and More; More links to Orders, payments, appointments, notifications, blood requests, SOS and role-appropriate pharmacy stock. |
| Shared theme | Done | Shared palette, Bengali-first font, card styling and common theme radii are configured in `mobile/lib/shared/theme`. |
| Other design screens | Existing status | Waiting room, feedback entry, video call, and pharmacy-owner home are demo-only; no clinical or video-call integration was added. |

## Batch 4 implementation status

| Area | Status | Update |
|---|---|---|
| Payment history | Done | Aggregates current-user demo orders and appointments, groups by month, and labels totals/actions as DEMO. Order API now includes its creation timestamp. |
| Demo checkout | Done | Added an appointment-owner-scoped demo endpoint; it creates no charge or persisted payment. |
| Medicine details and map | Done | Catalog information and MRP are shown in tabs; pharmacy stock markers use backend coordinates when available. |
| Edit profile and language | Done | Profile edits require acknowledgement of the privacy note; language selection persists through settings API. |
| Login and OTP | Done | Email/password flow and OTP are presented accurately; Google is only a demo preview and OTP remains a demo code. |
| SOS, blood request, pharmacy stock | Done | Shared-theme cards, sample labels and retry/error layouts; SOS retains Call 999 and API role/ownership checks remain unchanged. |
| Offline/error state | Done | Shared panel offers retry and does not show fabricated cached content. |
