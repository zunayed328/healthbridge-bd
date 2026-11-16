# HealthBridge BD — 6–8 Minute Defense Demo

Use the local demo environment and clearly identify all records and metrics as **Sample data**. This script demonstrates software behavior; it does not demonstrate clinical approval or real institutional integration.

## Before the demo

- Start Docker Desktop.
- Confirm the Postgres and Redis containers are healthy.
- Start the API and confirm `http://localhost:8000/docs` loads.
- Open the Flutter app and the admin page at `http://localhost:3000`.

## Demo admin login

Create the administrator account locally before the demo by using the project's local admin setup process. Never write the administrator password in this file, source code, environment files, or any other tracked file.

## 1. Medicine Finder — 45 seconds

**Click:** Open the Flutter app and choose **Medicine Finder**. Search for a seeded medicine and select it.

**Say:** “The patient can search the medicine catalog and see the available information. The screen marks these records as Sample data.”

**Limitation:** The catalog and prices are prototype data and do not represent a national or live inventory.

## 2. Pharmacy map — 45 seconds

**Click:** Open **Nearby pharmacies** and allow the map tiles to load. Point to a marker.

**Say:** “The map uses pharmacy latitude and longitude returned by the nearby-pharmacy API. Pharmacies with missing coordinates are safely omitted from the map.”

**Limitation:** Locations are sample records; map presence does not mean a pharmacy is endorsed or currently open.

## 3. Availability — 45 seconds

**Click:** Return to Medicine Finder, tap the medicine, and open the availability sheet.

**Say:** “This read-only lookup lists pharmacies and their current prototype stock status, including empty and error states.”

**Limitation:** Stock status is only as current as the demo database and is not a reservation or purchase guarantee.

## 4. Barcode scanner — 50 seconds

**Click:** Open **Scanner**. Try the camera in Chrome, then show the manual barcode field as the fallback. Use a sample barcode.

**Say:** “The camera and manual paths enter the same scan flow. The result describes a catalog match or a risk category; it does not claim that a package is authentic.”

**Limitation:** A barcode or catalog match cannot prove chemical authenticity or package integrity. The result is an information and risk assessment.

## 5. Symptom checker — 45 seconds

**Click:** Open **Symptom checker**, enter the prepared sample symptoms, and submit.

**Say:** “The output is triage-only: self-care, see a doctor, or emergency, with red flags and a bilingual disclaimer. The rule-based emergency flag is preserved.”

**Limitation:** This is not a diagnosis and must not replace a clinician or emergency service.

## 6. Prescription scan demo — 55 seconds

**Click:** Open **Prescription scan (demo)** from the home actions, paste the prepared sample text, edit a medicine item, and tick every confirmation box.

**Say:** “This is a dependency-free parser demonstration. The Use this list action stays disabled until the user confirms every detected medicine.”

**Limitation:** It is not real OCR. Names, strength, dosage, duration, route, date, and doctor information must be checked by a doctor or pharmacist.

## 7. Mock WhatsApp stock bot — 45 seconds

**Click:** Send a local POST request to `/api/v1/webhooks/whatsapp/mock` with a sample medicine query, then show an unknown or help query.

**Say:** “The webhook simulates a bilingual stock reply and ends with the Mock demo - sample data marker. It does not contact WhatsApp.”

**Limitation:** There are no Meta or Twilio credentials, real phone integrations, or delivery guarantees.

## 8. Admin dashboard — 45 seconds

**Click:** Open the Next.js admin at `http://localhost:3000`, sign in with the local demo administrator, and show the report metrics and federated monitor.

**Say:** “The admin routes require authentication and an admin role. Dashboard figures are explicitly labelled Sample data.”

**Limitation:** This is a research prototype dashboard. The report counts and pharmacy records are not production compliance evidence.

## 9. Federated-learning demo — 50 seconds

**Click:** Point to the federated monitor, then show `ml/evaluation/federated_results_synthetic_demo.json` if needed.

**Say:** “The experiment uses three simulated non-IID nodes, five FedAvg rounds, and a fixed seed on DS-1. The result is labelled: Synthetic demo (DS-1, 100 synthetic examples). Not real clinical data. Metrics are NOT real-world model accuracy.”

**Limitation:** These are local simulation metrics. There are no real hospitals, secure aggregation, differential privacy, or clinical validation.

## Likely examiner questions and honest answers

1. **Is this a medical device?**  
   No. It is a BUBT capstone prototype for information and research demonstrations.

2. **Does the scanner prove a medicine is authentic?**  
   No. It reports catalog and package-risk information; a match cannot prove authenticity.

3. **Are the pharmacies and prices real-time?**  
   No. The prototype uses sample records and a local API/database.

4. **Why does the symptom checker not show a disease percentage?**  
   Percentages could imply unsupported diagnostic certainty. The system shows triage, red flags, and a disclaimer instead.

5. **Can the prescription parser be used without review?**  
   No. Human confirmation is mandatory before the list can be used.

6. **Is the WhatsApp bot connected to Meta or Twilio?**  
   No. It is a local mock webhook with sample data and no external credentials.

7. **What does federated learning mean in this demo?**  
   Three simulated nodes train locally and share model parameters for a local FedAvg simulation; it is not a real hospital deployment.

8. **Are the ML metrics real-world accuracy?**  
   No. DS-1 has only 100 synthetic examples, so the metrics are not real-world model accuracy.

9. **How are admin routes protected?**  
   The backend applies authentication and an admin-role dependency to the admin router; this does not make the prototype a complete production security review.

10. **What would be needed before clinical deployment?**  
    Clinical validation, approved governance, privacy and security review, monitoring, larger representative data, and qualified medical oversight.
