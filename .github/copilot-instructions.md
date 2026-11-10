# HealthBridge BD - rules for every agent session

Stack: Flutter (mobile/), FastAPI + SQLAlchemy + Alembic (backend/), PostgreSQL/PostGIS, Redis. BUBT capstone prototype.

## Working rules
- Do only the requested task. Touch only the files named in the task. No refactors and no dependency changes unless asked.
- Never remove or rewrite working logic.
- Never run git add, git commit or git push. The user does that. At the end of every task, list every file you changed.
- Backend: a new table = SQLAlchemy model + Alembic migration + Pydantic schema + router in app/api/v1 registered in main.py + pytest in backend/tests.
- Mobile: screens in lib/features/<feature>/, API calls only through lib/core/services, colors and theme from lib/shared/theme, reusable widgets in lib/shared/widgets. Bengali first, English second.
- Never hardcode secrets, passwords, tokens or IP addresses (use --dart-define=API_BASE_URL).
- After changes run: flutter analyze (mobile) or pytest (backend) and show the FULL output. Never say "works" without output.

## Truth and safety rules (never break)
- No fake claims: DGDA, BMDC, WHO, PCI-DSS, "verified", "approved", fake hotlines, real doctors/users/payments.
- Seed data is labeled "Sample data". Payments are labeled "Sandbox - demo, no real money". Footer: "BUBT capstone prototype".
- Symptom checker: triage only, no diagnosis, no disease percentages. ML must never downgrade a rule-based emergency flag.
- Medicine scan: barcode match is not proof of genuine. Use only the existing honest labels.
- SOS always keeps a "Call 999" button.
- Images in docs/design are layout references only. Never copy their text. Read docs/design/DESIGN_INDEX.md for the per-screen notes.
