# HealthBridge BD - UI design reference (sorted)
Use these images for LAYOUT AND WORKFLOW ONLY. Never copy placeholder text. See the Notes column for what must be fixed per screen.
Global bans: DGDA/BMDC/WHO/PCI-DSS/'Verified'/'Approved' claims, REC indicator, fake hotlines, disease percentages, fake user names, fake counts, outbreak banners, company names. Footer: 'BUBT capstone prototype'. Label sample data. SOS always keeps 'Call 999'.
Source = file (A = screen.pdf, B = screen (1).pdf) and page number in the original PDFs.

| # | File | Group | Source | Notes |
|---|---|---|---|---|
| 01 | 01_login_role_select.png | Auth | A p15 | Remove 'BMDC & DGDA compliant' line and fake company footer. Doctor/Pharmacy roles are Tier B. |
| 02 | 02_otp_verification.png | Auth | B p2 | Remove '256-bit SSL' and 'BMDC & DGDA' claims. Needs an auth decision (email+password vs OTP). |
| 03 | 03_home_main.png | Home | A p14 | MAIN home reference. No fake name/greeting, no notification count, no doctors list until real data exists. |
| 04 | 04_home_alt_reference.png | Home | A p13 | Layout reference only. Contains Dengue outbreak banner and fake greeting: do NOT build those. |
| 05 | 05_global_search_results.png | Search | B p11 | Header title is wrong in the design ('Payment Hist...'); use 'Search'. Ratings/verified text must be sample data. |
| 06 | 06_alerts_notifications_feed.png | Search | B p1 | No outbreak alerts or fake community points. Show only real events (appointment reminders, order status). |
| 07 | 07_doctor_list.png | Doctor | A p7 | Mark doctors as sample data. 'Verified' wording needs a clear meaning. |
| 08 | 08_doctor_profile_booking.png | Doctor | A p9 | Wide web-style layout: adapt to a phone width. Sample badges only. |
| 09 | 09_checkout_payment.png | Payment | A p5 | Remove 'PCI-DSS Compliant', 'bKash Verified Merchant', 'Bank approved'. Label 'Sandbox payment, demo mode, no real money'. |
| 10 | 10_payment_success_appointment_confirmed.png | Payment | B p4 | Keep layout. Label as sandbox. |
| 11 | 11_my_appointments.png | Appointments | A p2 | Header title wrong in design ('Payment Hist...'); use 'My Appointments'. Same page appears twice in the PDFs. |
| 12 | 12_waiting_room_precall.png | Consultation | B p15 | Queue number/wait time must come from real data or be removed. |
| 13 | 13_video_call.png | Consultation | B p14 | Remove REC indicator and '256-bit BMDC Encrypted'. Use honest text like 'Jitsi encrypted call' only if true. |
| 14 | 14_video_call_alt_view.png | Consultation | B p16 | Alternate call view (Mute/Speaker). Remove REC. |
| 15 | 15_doctor_feedback.png | Doctor | A p8 | Rating form after consultation. |
| 16 | 16_payment_history.png | Payment | B p3 | Sandbox transactions only. Label 'demo'. |
| 17 | 17_medicine_details.png | Medicine | A p16 | Label 'sample data'. No DGDA registration/licence claims. |
| 18 | 18_medicine_availability_map.png | Medicine | A p18 | Needs flutter_map + OpenStreetMap. Stock info must come from real inventory data. |
| 19 | 19_medicine_order_cart.png | Medicine | A p17 | Sandbox payment only. Remove '100% cashless secure' style text. |
| 20 | 20_barcode_scanner_camera.png | Scanner | B p7 | Use the app's existing honest result labels. Remove 'DGDA verified' wording. |
| 21 | 21_scan_result_authentic.png | Scanner | B p13 | Never show 'genuine', '95%' or 'DGDA verified'. Allowed labels: Catalog match / Info found but package unverified / Unverified / Suspicious / Expired / Price mismatch. |
| 22 | 22_fake_medicine_warning.png | Scanner | A p6 | Remove DGDA hotline shown as verified and the 'Report to DGDA (1-click)' button. |
| 23 | 23_prescription_scan.png | Prescription | B p6 | P0 gap, 0% built. User must confirm every detected field. Remove 'BMDC Read-enabled'. |
| 24 | 24_ai_symptom_checker.png | Symptoms | A p1 | NO disease percentages (Typhoid 95%, Dengue 45%). Use triage categories + confidence + abstain option. Same page appears twice in the PDFs. |
| 25 | 25_sos_active.png | Emergency | B p10 | Keep 'Call 999'. Remove '50 pharmacies alerted' and live donor counts unless real. |
| 26 | 26_emergency_blood_request.png | Emergency | A p3 | Tier B. Blood request board needs backend. |
| 27 | 27_health_records.png | Records | A p12 | Matches the Records tab. Vaccination/medication reminder data must be user-entered. |
| 28 | 28_profile_hub.png | Profile | B p12 | Badges (Silver Pro, Fake Hunter) are sample gamification: label as such. |
| 29 | 29_edit_patient_profile.png | Profile | A p10 | Emergency contact + allergies/conditions are sensitive: add consent and privacy note. |
| 30 | 30_change_password.png | Profile | A p4 | Remove 'BMDC & health data protection SSL' footer. |
| 31 | 31_settings.png | Settings | B p9 | LOW RESOLUTION in the PDF. Re-export from Stitch/Figma if possible. |
| 32 | 32_language_selection.png | Settings | B p8 | Bengali / English. Needs app restart note only if true. |
| 33 | 33_offline_no_internet.png | System | A p11 | Offline mode: only show cached features that really exist. |
| 34 | 34_pharmacy_dashboard.png | Pharmacy role | B p5 | Tier B. Remove 'WhatsApp Business Integration' until it exists. |

Duplicates in the original PDFs: A p1 = B p17 (AI symptom checker), A p2 = B p18 (appointments).
