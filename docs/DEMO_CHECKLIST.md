# Manual Demo Checklist

Use only local sample data. Do not treat any result as clinical approval, authenticity proof, or real-time institutional data.

## Environment

- [ ] Docker Desktop is running.
- [ ] Postgres is healthy.
- [ ] Redis is healthy.
- [ ] API is running and `http://localhost:8000/docs` loads.
- [ ] Flutter app is open.
- [ ] Admin page is open at `http://localhost:3000`.

## Chrome scanner checks

- [ ] Open Scanner and try camera scanning.
- [ ] Deny camera permission or use a device without a camera.
- [ ] Confirm the camera error is shown and manual barcode entry remains available.
- [ ] Enter a sample barcode manually and submit it.

## Pharmacy map checks

- [ ] Open Nearby pharmacies.
- [ ] Confirm markers are placed from returned latitude/longitude.
- [ ] Confirm records with missing coordinates do not create markers.

## Prescription OCR demo checks

- [ ] Open Prescription scan (demo) from the home actions.
- [ ] Paste sample text and parse it.
- [ ] Edit a detected medicine item.
- [ ] Confirm the Use this list button stays disabled until every item is checked.
- [ ] Tap Confirm/Use this list only after reviewing every item.

## Admin checks

- [ ] Sign in with the locally created admin account.
- [ ] Confirm report metrics and federated monitor are labelled Sample data.
- [ ] Do not record or display the admin password.

Footer: BUBT capstone prototype.
