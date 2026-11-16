# Capstone Report Outline

## Abstract

- HealthBridge BD is a BUBT capstone prototype for health-information and research demonstrations.
- The project combines a Flutter client, FastAPI services, PostgreSQL/PostGIS, Redis, and a Next.js admin view.
- Results and seeded records are local sample data, not clinical evidence.

## Problem

- Patients need clearer access to medicine information, pharmacy availability, and basic triage guidance.
- Prototype workflows must communicate uncertainty and avoid implying diagnosis or medicine authenticity.

## Objectives

- Demonstrate medicine search, pharmacy lookup, barcode risk information, symptom triage, and prescription-text review.
- Provide a protected admin view for sample suspicious reports and synthetic federated-learning results.
- Keep human confirmation and safety disclaimers in the user flows.

## Architecture

- Flutter contains the mobile screens and calls backend services through shared API clients.
- FastAPI exposes versioned REST endpoints and uses SQLAlchemy with PostgreSQL/PostGIS.
- Redis, the Next.js admin page, and the local ML evaluation assets support the prototype environment.

## Features

- Medicine catalog search and pharmacy availability use seeded sample records.
- Scanner camera and manual barcode paths share the same catalog/risk flow.
- Symptom checking is triage-only, while prescription parsing requires review before list use.

## Methodology

- Backend behavior is tested with pytest and mocked database responses where appropriate.
- The federated-learning demonstration uses simulated non-IID nodes and local FedAvg evaluation data.
- Manual Chrome checks cover camera fallback, map markers, OCR confirmation, admin access, and service readiness.

## Results

- The application demonstrates the documented flows using local sample data.
- Federated results are labelled synthetic demo data and are not real-world model accuracy.
- No result should be presented as clinical validation, authenticity proof, or production performance.

## Limitations

- The prototype has no clinical validation, real hospital deployment, or live national inventory integration.
- Barcode matching cannot prove chemical authenticity or package integrity.
- Synthetic metrics, sample pharmacies, and prototype stock records do not represent production outcomes.

## Ethics and safety

- Triage output is not a diagnosis and retains rule-based emergency handling.
- The interface keeps sample-data and prototype disclaimers visible for relevant records and metrics.
- Demonstrations must not expose passwords or claim approval by a medical or regulatory institution.

## Future work

- Conduct qualified clinical, privacy, security, and governance reviews before any deployment consideration.
- Evaluate with larger representative datasets and establish monitoring and human oversight.
- Replace prototype integrations only after requirements, consent, and operational safeguards are defined.

## References

- Project API and architecture documentation in `docs/api/` and `docs/architecture/`.
- Design notes in `docs/design/DESIGN_INDEX.md`.
- Synthetic federated-learning evaluation material in `ml/evaluation/`.
