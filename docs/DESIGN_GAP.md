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
| Find doctor | Done | Specialty chips, fee/distance sorting, sample doctor API and booking button. |
| Doctor profile+booking | Done | Date strip, time slots, consultation chips, sample fee and demo booking. |
| Appointments | Done | Upcoming/Completed/Cancelled tabs and cancel action use sample appointments. |
| Doctor feedback | Missing | No feedback screen or endpoint. |
| Checkout | Done | Demo-only checkout with no real credential collection. |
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
