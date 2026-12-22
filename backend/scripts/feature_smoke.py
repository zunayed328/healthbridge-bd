import asyncio
import json
import os
import secrets
import sys
import uuid
from datetime import date, timedelta
from pathlib import Path
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen


ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

API_BASE = os.getenv(
    "SMOKE_BASE_URL", "http://localhost:8000/api/v1"
).rstrip("/")
patient_email = os.getenv(
    "SMOKE_PATIENT_EMAIL", f"smoke-{uuid.uuid4().hex}@example.com"
)
patient_password = os.getenv("SMOKE_PATIENT_PASSWORD") or secrets.token_urlsafe(24)
pharmacy_email = os.getenv(
    "SMOKE_PHARMACY_EMAIL", f"smoke-pharmacy-{uuid.uuid4().hex}@example.com"
)
pharmacy_password = (
    os.getenv("SMOKE_PHARMACY_PASSWORD") or secrets.token_urlsafe(24)
)
new_patient_password = secrets.token_urlsafe(24)
results = []
state = {}


class SmokeFailure(Exception):
    pass


def request(method, path, token=None, payload=None, expected=200):
    headers = {"Accept": "application/json"}
    body = None
    if payload is not None:
        headers["Content-Type"] = "application/json"
        body = json.dumps(payload).encode("utf-8")
    if token:
        headers["Authorization"] = f"Bearer {token}"
    req = Request(
        f"{API_BASE}{path}",
        data=body,
        headers=headers,
        method=method,
    )
    try:
        with urlopen(req, timeout=15) as response:
            status = response.status
            content = response.read()
    except HTTPError as error:
        if error.code == expected:
            return None
        raise SmokeFailure(f"{method} {path}: HTTP {error.code}") from None
    except (TimeoutError, URLError, OSError) as error:
        raise SmokeFailure(
            f"{method} {path}: {type(error).__name__}"
        ) from None
    if status != expected:
        raise SmokeFailure(f"{method} {path}: HTTP {status}")
    if not content:
        return None
    try:
        return json.loads(content)
    except json.JSONDecodeError:
        return content.decode("utf-8")


def require(condition, message):
    if not condition:
        raise SmokeFailure(message)


def run_feature(name, operation, requires=()):
    missing = [key for key in requires if key not in state]
    if missing:
        results.append((name, False))
        print(f"FAIL | {name} | setup unavailable")
        return
    try:
        operation()
    except Exception as error:
        results.append((name, False))
        print(f"FAIL | {name} | {error}")
    else:
        results.append((name, True))
        print(f"PASS | {name}")


def role_for_pharmacy(email):
    async def promote():
        from sqlalchemy import select

        from app.core.database import AsyncSessionLocal, engine
        from app.models.user import Role, User

        try:
            async with AsyncSessionLocal() as db:
                user = (
                    await db.execute(select(User).where(User.email == email))
                ).scalar_one()
                role = (
                    await db.execute(select(Role).where(Role.name == "pharmacy"))
                ).scalar_one()
                user.role_id = role.id
                await db.commit()
        finally:
            await engine.dispose()

    asyncio.run(promote())


def register_and_login():
    state.setdefault("registered_emails", []).append(patient_email)
    request(
        "POST",
        "/auth/register",
        payload={
            "email": patient_email,
            "full_name": "Smoke Patient",
            "password": patient_password,
        },
        expected=201,
    )
    state["registered_emails"].append(pharmacy_email)
    request(
        "POST",
        "/auth/register",
        payload={
            "email": pharmacy_email,
            "full_name": "Smoke Pharmacy",
            "password": pharmacy_password,
        },
        expected=201,
    )
    role_for_pharmacy(pharmacy_email)
    patient = request(
        "POST",
        "/auth/login",
        payload={"email": patient_email, "password": patient_password},
    )
    pharmacy = request(
        "POST",
        "/auth/login",
        payload={"email": pharmacy_email, "password": pharmacy_password},
    )
    state["patient_token"] = patient["access_token"]
    state["pharmacy_token"] = pharmacy["access_token"]
    state["patient_id"] = request(
        "GET", "/auth/me", token=state["patient_token"]
    )["id"]
    state["pharmacy_id"] = request(
        "GET", "/auth/me", token=state["pharmacy_token"]
    )["id"]


def test_profile():
    token = state["patient_token"]
    request("GET", "/demo/profile", token=token)
    updated = request(
        "PUT",
        "/demo/profile",
        token=token,
        payload={"name": "Smoke Patient", "blood_group": "O+"},
    )
    require(updated["name"] == "Smoke Patient", "profile update not returned")


def test_password_change():
    token = state["patient_token"]
    request(
        "POST",
        "/auth/password/change",
        token=token,
        payload={
            "current_password": patient_password,
            "new_password": new_patient_password,
        },
    )
    logged_in = request(
        "POST",
        "/auth/login",
        payload={
            "email": patient_email,
            "password": new_patient_password,
        },
    )
    state["patient_token"] = logged_in["access_token"]


def test_demo_otp():
    email = patient_email
    sent = request("POST", "/auth/otp/send", payload={"email": email})
    require(sent.get("demo_code"), "demo OTP code is unavailable")
    verified = request(
        "POST",
        "/auth/otp/verify",
        payload={"email": email, "code": sent["demo_code"]},
    )
    require(verified.get("verified") is True, "demo OTP was not verified")


def test_settings_language():
    token = state["patient_token"]
    original = request("GET", "/demo/settings", token=token)
    changed = request(
        "PUT",
        "/demo/settings",
        token=token,
        payload={
            "language": "en" if original.get("language") != "en" else "bn",
            "notifications_enabled": original.get(
                "notifications_enabled", True
            ),
        },
    )
    require(changed.get("language") != original.get("language"), "language not updated")
    request(
        "PUT",
        "/demo/settings",
        token=token,
        payload=original,
    )


def test_doctors():
    response = request("GET", "/demo/doctors")
    doctors = response.get("doctors", [])
    require(doctors, "no sample doctors returned")
    state["doctor"] = doctors[0]
    query = state["doctor"]["specialty"].casefold()
    require(
        any(query in item["specialty"].casefold() for item in doctors),
        "doctor list cannot be searched by specialty",
    )


def test_booking():
    doctor = state["doctor"]
    appointment = request(
        "POST",
        "/demo/appointments",
        token=state["patient_token"],
        payload={
            "doctor_id": doctor["id"],
            "date": (date.today() + timedelta(days=5)).isoformat(),
            "time": "10:00",
            "consultation_type": "video",
        },
    )
    require(appointment.get("id"), "booking response has no id")
    state["appointment_id"] = appointment["id"]
    listed = request(
        "GET", "/demo/appointments", token=state["patient_token"]
    )
    require(
        any(item["id"] == appointment["id"] for item in listed["appointments"]),
        "new booking is missing from appointment list",
    )


def test_demo_payment():
    appointment_id = state["appointment_id"]
    request(
        "POST",
        f"/demo/payments/demo",
        token=state["patient_token"],
        payload={"appointment_id": appointment_id},
    )


def test_cancel_appointment():
    appointment_id = state["appointment_id"]
    cancelled = request(
        "POST",
        f"/demo/appointments/{appointment_id}/cancel",
        token=state["patient_token"],
    )
    require(cancelled.get("status") == "cancelled", "appointment not cancelled")


def test_feedback():
    request(
        "POST",
        "/demo/feedback",
        token=state["patient_token"],
        payload={
            "appointment_id": state["appointment_id"],
            "rating": 5,
            "comment": "Feature smoke test",
        },
    )


def test_orders():
    created = request(
        "POST",
        "/demo/orders",
        token=state["patient_token"],
        payload={"items": [{"name": "Sample medicine", "quantity": 1}], "total": 1},
    )
    require(created.get("id"), "order response has no id")
    orders = request("GET", "/demo/orders", token=state["patient_token"])
    require(any(item["id"] == created["id"] for item in orders["orders"]), "order missing from history")


def test_payment_history():
    orders = request("GET", "/demo/orders", token=state["patient_token"])
    appointments = request(
        "GET", "/demo/appointments", token=state["patient_token"]
    )
    require(
        "orders" in orders and "appointments" in appointments,
        "payment history sources returned an unexpected shape",
    )


def test_health_records():
    token = state["patient_token"]
    record = request(
        "POST",
        "/demo/records",
        token=token,
        payload={
            "record_type": "medicine",
            "title": "Feature smoke record",
            "details": "Sample data",
        },
    )
    record_id = record["id"]
    request(
        "PATCH",
        f"/demo/records/{record_id}",
        token=token,
        payload={"morning": True},
    )
    records = request("GET", "/demo/records", token=token)
    updated = next(item for item in records["records"] if item["id"] == record_id)
    require(updated["morning"], "record update was not persisted")
    request("DELETE", f"/demo/records/{record_id}", token=token)


def test_medicine_search():
    response = request("GET", "/medicines/search?q=napa")
    medicines = response.get("medicines", [])
    require(medicines, "medicine search returned no sample matches")
    state["medicine"] = medicines[0]


def test_pharmacies_and_availability():
    response = request(
        "GET", "/pharmacies/nearby?lat=23.7461&lng=90.3742&radius_km=10"
    )
    require("pharmacies" in response, "nearby response has no pharmacies field")
    pharmacies = response["pharmacies"]
    require(pharmacies, "no sample pharmacies returned")
    state["pharmacy"] = pharmacies[0]
    availability = request(
        "GET",
        f"/inventory/medicine/{state['medicine']['id']}/availability"
        "?lat=23.7461&lng=90.3742&radius_km=10",
    )
    require("pharmacies" in availability, "availability response is malformed")


def test_stock_update():
    pharmacy = state["pharmacy"]
    inventory = request(
        "GET", f"/inventory/pharmacy/{pharmacy['id']}"
    )
    items = inventory.get("items", [])
    require(items, "selected sample pharmacy has no inventory to safely update")
    item = items[0]
    payload = {
        "medicine_id": item["medicine_id"],
        "stock_status": item["stock_status"],
        "quantity": item["quantity"],
        "price_per_unit": item["price_per_unit"],
        "notes": item["notes"],
        "update_source": "feature_smoke",
    }
    request(
        "POST",
        f"/inventory/pharmacy/{pharmacy['id']}/update",
        token=state["patient_token"],
        payload=payload,
        expected=403,
    )
    result = request(
        "POST",
        f"/inventory/pharmacy/{pharmacy['id']}/update",
        token=state["pharmacy_token"],
        payload=payload,
    )
    require(result.get("success") is True, "stock update was not accepted")


def test_scanner():
    barcode = state["medicine"].get("barcode")
    require(barcode, "sample medicine has no barcode")
    result = request("GET", f"/medicines/barcode/{barcode}")
    require(result.get("barcode_scanned") == barcode, "barcode response mismatch")
    report = request(
        "POST",
        "/medicines/report-suspicious",
        payload={
            "barcode": barcode,
            "medicine_name": state["medicine"]["brand_name"],
            "report_reason": "other",
            "description": "Smoke-test report; no package assessment.",
            "is_anonymous": True,
        },
        expected=200,
    )
    state["report_id"] = report["id"]


def test_sos():
    token = state["patient_token"]
    alert = request(
        "POST",
        "/demo/sos",
        token=token,
        payload={"message": "Feature smoke test"},
    )
    listed = request("GET", "/demo/sos", token=token)
    item = next(row for row in listed["alerts"] if row["id"] == alert["id"])
    responses = item.get("responses", [])
    require(responses, "SOS alert did not notify sample pharmacies")
    request(
        "POST",
        f"/demo/sos/{alert['id']}/accept",
        token=token,
        payload={"pharmacy_id": responses[0]["pharmacy_id"]},
        expected=403,  # only the notified pharmacy's owner may accept
    )


def test_blood_request():
    patient_token = state["patient_token"]
    created = request(
        "POST",
        "/demo/blood",
        token=patient_token,
        payload={
            "blood_group": "O+",
            "location": "Feature smoke test",
            "urgency": "normal",
            "requester_name": "Smoke Patient",
            "requester_phone": "smoke-test",
            "hospital": "Sample hospital",
            "units_needed": 1,
        },
    )
    request(
        "POST",
        f"/demo/blood/{created['id']}/accept",
        token=state["pharmacy_token"],
        payload={
            "donor_name": "Smoke Pharmacy",
            "donor_phone": "smoke-test",
        },
    )
    fulfilled = request(
        "POST",
        f"/demo/blood/{created['id']}/fulfill",
        token=patient_token,
    )
    require(fulfilled.get("status") == "fulfilled", "blood request not fulfilled")
    listed = request("GET", "/demo/blood", token=patient_token)
    require(
        any(row["id"] == created["id"] for row in listed["requests"]),
        "blood request missing from list",
    )


def test_notifications():
    token = state["patient_token"]
    response = request("GET", "/demo/notifications", token=token)
    notifications = response.get("notifications", [])
    require(notifications, "no sample notifications returned")
    item = notifications[0]
    request(
        "POST",
        f"/demo/notifications/{item['id']}/read",
        token=token,
    )
    refreshed = request("GET", "/demo/notifications", token=token)
    result = next(row for row in refreshed["notifications"] if row["id"] == item["id"])
    require(result.get("is_read") is True, "read state was not persisted")


def test_triage():
    response = request(
        "POST",
        "/ml/triage",
        payload={"symptom_text": "mild headache"},
    )
    require(
        "triage_category" in response and "disclaimer" in response,
        "triage response is incomplete",
    )


def test_whatsapp_webhook():
    response = request(
        "POST",
        "/webhooks/whatsapp/mock",
        payload={"from": "ignored", "text": "napa in"},
    )
    require(
        isinstance(response, str) and "[Mock demo - sample data]" in response,
        "mock reply is malformed",
    )


def test_admin_requires_auth():
    request("GET", "/admin/stats", expected=401)


def cleanup_users():
    async def cleanup():
        from sqlalchemy import delete, or_, select

        from app.core.database import AsyncSessionLocal, engine
        from app.models.design_batch2 import (
            Appointment,
            BloodRequest,
            DoctorFeedback,
            HealthRecord,
            MedicineOrder,
            NotificationRead,
            SosAlert,
            SosResponse,
            UserProfile,
            UserSetting,
        )
        from app.models.suspicious_report import SuspiciousReport
        from app.models.user import User

        try:
            async with AsyncSessionLocal() as db:
                registered_emails = state.get("registered_emails", [])
                users = []
                if registered_emails:
                    users = (
                        await db.execute(
                            select(User).where(User.email.in_(registered_emails))
                        )
                    ).scalars().all()
                user_ids = [user.id for user in users]
                if user_ids:
                    alert_ids = select(SosAlert.id).where(SosAlert.user_id.in_(user_ids))
                    await db.execute(
                        delete(SosResponse).where(SosResponse.alert_id.in_(alert_ids))
                    )
                    await db.execute(
                        delete(DoctorFeedback).where(
                            DoctorFeedback.user_id.in_(user_ids)
                        )
                    )
                    await db.execute(
                        delete(NotificationRead).where(
                            NotificationRead.user_id.in_(user_ids)
                        )
                    )
                    await db.execute(
                        delete(Appointment).where(Appointment.user_id.in_(user_ids))
                    )
                    await db.execute(
                        delete(HealthRecord).where(HealthRecord.user_id.in_(user_ids))
                    )
                    await db.execute(
                        delete(MedicineOrder).where(MedicineOrder.user_id.in_(user_ids))
                    )
                    await db.execute(
                        delete(SosAlert).where(SosAlert.user_id.in_(user_ids))
                    )
                    await db.execute(
                        delete(BloodRequest).where(
                            or_(
                                BloodRequest.user_id.in_(user_ids),
                                BloodRequest.donor_user_id.in_(user_ids),
                            )
                        )
                    )
                    await db.execute(
                        delete(UserProfile).where(UserProfile.user_id.in_(user_ids))
                    )
                    await db.execute(
                        delete(UserSetting).where(UserSetting.user_id.in_(user_ids))
                    )
                    for user in users:
                        await db.delete(user)
                if state.get("report_id"):
                    await db.execute(
                        delete(SuspiciousReport).where(
                            SuspiciousReport.id == uuid.UUID(state["report_id"])
                        )
                    )
                await db.commit()
        finally:
            await engine.dispose()

    asyncio.run(cleanup())


def main():
    run_feature("register/login", register_and_login)
    run_feature("demo OTP send/verify", test_demo_otp, ("patient_token",))
    run_feature("profile get/update", test_profile, ("patient_token",))
    run_feature("settings/language", test_settings_language, ("patient_token",))
    run_feature("doctors list/search", test_doctors)
    run_feature("booking and appointments list", test_booking, ("doctor", "patient_token"))
    run_feature("demo payment", test_demo_payment, ("appointment_id", "patient_token"))
    run_feature("appointment cancel", test_cancel_appointment, ("appointment_id", "patient_token"))
    run_feature("feedback", test_feedback, ("appointment_id", "patient_token"))
    run_feature("orders create/list", test_orders, ("patient_token",))
    run_feature("payments history sources", test_payment_history, ("patient_token",))
    run_feature("health records CRUD", test_health_records, ("patient_token",))
    run_feature("medicine search", test_medicine_search)
    run_feature("barcode lookup/report", test_scanner, ("medicine",))
    run_feature(
        "pharmacies nearby/medicine availability",
        test_pharmacies_and_availability,
        ("medicine",),
    )
    run_feature(
        "stock update (pharmacy role)",
        test_stock_update,
        ("pharmacy", "pharmacy_token", "patient_token"),
    )
    run_feature("SOS create/accept/list", test_sos, ("patient_token",))
    run_feature(
        "blood request create/accept/fulfil",
        test_blood_request,
        ("pharmacy_token", "patient_token"),
    )
    run_feature("notifications list/mark read", test_notifications, ("patient_token",))
    run_feature("symptom triage", test_triage)
    run_feature("mock WhatsApp webhook", test_whatsapp_webhook)
    run_feature("admin stats rejects unauthenticated request", test_admin_requires_auth)
    run_feature("password change", test_password_change, ("patient_token",))
    if state.get("registered_emails") or state.get("report_id"):
        try:
            cleanup_users()
        except Exception as error:
            results.append(("temporary account cleanup", False))
            print(f"FAIL | temporary account cleanup | {type(error).__name__}")
        else:
            results.append(("temporary account cleanup", True))
    failed = sum(not passed for _, passed in results)
    print(f"\nFeature smoke: {len(results) - failed} PASS, {failed} FAIL")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
