"""Regression tests for the P0 findings of the December 2026 audit."""

import uuid
from types import SimpleNamespace
from unittest.mock import AsyncMock, Mock

import pytest
from fastapi import HTTPException
from fastapi.testclient import TestClient
from pydantic import ValidationError

from app.api.v1 import auth
from app.api.v1.clinical import issue_clinical_prescription
from app.api.v1.demo import SosAccept, accept_sos, cancel_appointment
from app.api.v1.doctors import doctor_is_approved, update_my_doctor_profile
from app.api.v1.orders import OrderCreate, create_order
from app.api.v1.payments import init_sslcommerz_payment
from app.core import email as email_module
from app.core.crypto_passport import (
    DEMO_PUBLIC_KEY_B64,
    generate_signed_medicine_passport,
    verify_medicine_passport_signature,
)
from app.core.database import get_db
from app.core.dependencies import get_current_user
from app.core.rate_limit import SlidingWindowLimiter, client_ip
from app.core.security import create_access_token, get_password_hash, password_fingerprint
from app.main import app
from app.schemas.clinical import (
    ClinicalPrescriptionCreate,
    ClinicalPrescriptionItemCreate,
    DoctorProfileUpdate,
)
from app.schemas.payments import PaymentInitRequest
from app.schemas.user import LoginRequest, UserCreate
from app.services import health_chat_service
from app.services.triage_service import assess_symptoms


@pytest.fixture
def anyio_backend():
    return "asyncio"


def _doctor():
    return SimpleNamespace(
        id=uuid.uuid4(), full_name="Sample doctor", role=SimpleNamespace(name="doctor")
    )


def _profile(doctor, status="admin_approved", bmdc="self-reported"):
    return SimpleNamespace(
        id=uuid.uuid4(),
        user_id=doctor.id,
        verification_status=status,
        bmdc_registration_number=bmdc,
        experience_years=5,
        latitude=None,
        longitude=None,
    )


def _patient(role="patient"):
    return SimpleNamespace(
        id=uuid.uuid4(),
        full_name="Sample patient",
        email="patient@example.com",
        is_active=True,
        role=SimpleNamespace(name=role),
    )


def _medicine():
    return SimpleNamespace(
        id=uuid.uuid4(),
        brand_name="Sample tablet",
        generic_name="Sample generic",
        dosage_form="Tablet",
        is_active=True,
        mrp=12,
    )


def _rx(**fields):
    items = fields.pop("items", [{"medicine_id": uuid.uuid4()}])
    return ClinicalPrescriptionCreate(items=items, **fields)


# --- prescriptions -------------------------------------------------------


@pytest.mark.anyio
@pytest.mark.parametrize(
    ("status", "bmdc"),
    [
        ("pending_admin_review", "self-reported"),
        ("rejected", "self-reported"),
        ("admin_approved", "A-78432"),
        ("admin_approved", "A-78432-AB12"),
    ],
)
async def test_unreviewed_doctor_cannot_issue_a_prescription(status, bmdc):
    doctor = _doctor()
    db = AsyncMock()
    db.scalar.return_value = _profile(doctor, status, bmdc)

    with pytest.raises(HTTPException) as error:
        await issue_clinical_prescription(_rx(patient_id=uuid.uuid4()), doctor, db)

    assert error.value.status_code == 403
    db.commit.assert_not_awaited()


@pytest.mark.anyio
async def test_prescription_without_a_patient_is_refused_not_guessed():
    doctor = _doctor()
    db = AsyncMock()
    db.scalar.return_value = _profile(doctor)

    with pytest.raises(HTTPException) as error:
        await issue_clinical_prescription(_rx(patient_name="Rahim"), doctor, db)

    assert error.value.status_code == 422
    assert db.scalar.await_count == 1  # only the doctor's profile was read
    db.commit.assert_not_awaited()


@pytest.mark.anyio
@pytest.mark.parametrize("found", [None, _patient(role="doctor")])
async def test_prescription_needs_a_real_patient_account(found):
    doctor = _doctor()
    db = AsyncMock()
    db.scalar.side_effect = [_profile(doctor), found]

    with pytest.raises(HTTPException) as error:
        await issue_clinical_prescription(
            _rx(patient_email="someone@example.com"), doctor, db
        )

    assert error.value.status_code == 404
    db.commit.assert_not_awaited()


@pytest.mark.anyio
async def test_prescription_patient_must_match_the_appointment():
    doctor, patient = _doctor(), _patient()
    db = AsyncMock()
    db.scalar.side_effect = [
        _profile(doctor),
        SimpleNamespace(id=uuid.uuid4(), patient_id=uuid.uuid4(), status="pending"),
    ]
    db.get.return_value = patient

    with pytest.raises(HTTPException) as error:
        await issue_clinical_prescription(
            _rx(patient_id=patient.id, appointment_id=uuid.uuid4()), doctor, db
        )

    assert error.value.status_code == 422


@pytest.mark.anyio
async def test_unknown_medicine_is_never_replaced_by_another():
    doctor, patient = _doctor(), _patient()
    db = AsyncMock()
    db.scalar.return_value = _profile(doctor)
    db.get.side_effect = [patient, None]

    with pytest.raises(HTTPException) as error:
        await issue_clinical_prescription(_rx(patient_id=patient.id), doctor, db)

    assert error.value.status_code == 422
    db.commit.assert_not_awaited()


@pytest.mark.anyio
async def test_ambiguous_medicine_name_is_refused():
    doctor, patient = _doctor(), _patient()
    db = AsyncMock()
    db.scalar.return_value = _profile(doctor)
    db.get.return_value = patient
    db.scalars.return_value = SimpleNamespace(all=lambda: [_medicine(), _medicine()])

    with pytest.raises(HTTPException) as error:
        await issue_clinical_prescription(
            _rx(patient_id=patient.id, items=[{"medicine_name": "Napa"}]), doctor, db
        )

    assert error.value.status_code == 422


@pytest.mark.anyio
async def test_duplicate_medicine_is_reported_instead_of_dropped():
    doctor, patient, medicine = _doctor(), _patient(), _medicine()
    db = AsyncMock()
    db.scalar.return_value = _profile(doctor)
    db.get.side_effect = [patient, medicine, medicine]

    with pytest.raises(HTTPException) as error:
        await issue_clinical_prescription(
            _rx(
                patient_id=patient.id,
                items=[{"medicine_id": medicine.id}, {"medicine_id": medicine.id}],
            ),
            doctor,
            db,
        )

    assert error.value.status_code == 422


@pytest.mark.parametrize("schedule", ["9+0+9", "5+5+5", "0+0+0"])
def test_clinical_items_enforce_dose_limits(schedule):
    with pytest.raises(ValidationError):
        ClinicalPrescriptionItemCreate(
            medicine_id=uuid.uuid4(), dosage_schedule=schedule
        )


@pytest.mark.anyio
async def test_changing_credentials_sends_the_doctor_back_to_review():
    doctor = _doctor()
    profile = _profile(doctor)
    for field in ("specialty", "qualifications", "chamber_address"):
        setattr(profile, field, "old")
    profile.consultation_fee = 500
    profile.available_time_slots = []
    db = AsyncMock()
    db.scalar.return_value = profile

    await update_my_doctor_profile(
        DoctorProfileUpdate(consultation_fee=600), doctor, db
    )
    assert doctor_is_approved(profile)

    response = await update_my_doctor_profile(
        DoctorProfileUpdate(qualifications="new"), doctor, db
    )
    assert response["is_verified"] is False
    assert profile.verification_status == "pending_admin_review"


# --- orders and payments --------------------------------------------------


def _order_db(quantity=20, stock_status="in_stock", price=25):
    medicine = _medicine()
    row = (
        SimpleNamespace(
            stock_status=stock_status,
            quantity=quantity,
            price_per_unit=price,
            price=price,
        ),
        medicine,
    )
    db = AsyncMock()
    db.add = Mock()
    db.get.return_value = SimpleNamespace(is_active=True)
    db.execute.return_value = SimpleNamespace(all=lambda: [row])
    return db, medicine


def _order(medicine, total, quantity=2):
    return OrderCreate(
        pharmacy_id=uuid.uuid4(),
        total=total,
        items=[
            {
                "medicine_id": medicine.id,
                "name": "Renamed by client",
                "quantity": quantity,
                "unit_price": 0.01,
            }
        ],
    )


@pytest.mark.anyio
async def test_client_cannot_choose_the_order_price():
    db, medicine = _order_db()
    with pytest.raises(HTTPException) as error:
        await create_order(_order(medicine, total=1), SimpleNamespace(id=uuid.uuid4()), db)

    assert error.value.status_code == 409
    assert error.value.detail["code"] == "price_changed"
    assert error.value.detail["total"] == 50
    db.add.assert_not_called()


@pytest.mark.anyio
async def test_saved_order_uses_the_pharmacy_price_and_catalog_name():
    db, medicine = _order_db()
    response = await create_order(
        _order(medicine, total=50), SimpleNamespace(id=uuid.uuid4()), db
    )

    assert response["total"] == 50
    assert response["items"][0]["unit_price"] == 25
    assert response["items"][0]["name"] == "Sample tablet"


@pytest.mark.anyio
@pytest.mark.parametrize(
    "stock", [{"quantity": 1}, {"stock_status": "out_of_stock"}]
)
async def test_order_cannot_exceed_stock(stock):
    db, medicine = _order_db(**stock)
    with pytest.raises(HTTPException) as error:
        await create_order(
            _order(medicine, total=50), SimpleNamespace(id=uuid.uuid4()), db
        )
    assert error.value.status_code == 409


@pytest.mark.parametrize("quantity", [0, -3])
def test_order_rejects_non_positive_quantities(quantity):
    with pytest.raises(ValidationError):
        OrderCreate(items=[{"name": "Sample", "quantity": quantity}], total=10)


@pytest.mark.anyio
async def test_abandoned_sandbox_checkout_can_be_resumed(monkeypatch):
    from app.api.v1 import payments

    monkeypatch.setattr(payments.settings, "SSLCOMMERZ_STORE_ID", "")
    monkeypatch.setattr(payments.settings, "SSLCOMMERZ_STORE_PASSWD", "")
    order = SimpleNamespace(
        payment_status="initiated", payment_method="sslcommerz", total=50
    )
    pending = SimpleNamespace(
        id=uuid.uuid4(),
        target_type="order",
        target_id=uuid.uuid4(),
        amount=50,
        currency="BDT",
        tran_id="HB-PENDING",
        status="pending",
        mode="sandbox_simulation",
    )
    db = AsyncMock()
    db.add = Mock()
    db.scalar.side_effect = [order, pending]

    response = await init_sslcommerz_payment(
        PaymentInitRequest(target_type="order", target_id=pending.target_id),
        SimpleNamespace(id=uuid.uuid4(), phone_number=None),
        db,
    )

    assert response["transaction_id"] == "HB-PENDING"
    db.add.assert_not_called()


# --- demo flows -----------------------------------------------------------


@pytest.mark.anyio
async def test_only_the_notified_pharmacy_can_accept_an_sos():
    db = AsyncMock()
    db.add = Mock()
    db.get.return_value = SimpleNamespace(id=uuid.uuid4(), owner_id=uuid.uuid4())

    with pytest.raises(HTTPException) as error:
        await accept_sos(
            str(uuid.uuid4()),
            SosAccept(pharmacy_id=str(uuid.uuid4())),
            SimpleNamespace(id=uuid.uuid4()),
            db,
        )

    assert error.value.status_code == 403
    db.add.assert_not_called()


@pytest.mark.anyio
async def test_repeated_cancel_does_not_free_a_rebooked_slot():
    user_id = uuid.uuid4()
    db = AsyncMock()
    db.get.return_value = SimpleNamespace(
        id=uuid.uuid4(), user_id=user_id, status="cancelled"
    )

    response = await cancel_appointment(
        str(uuid.uuid4()), SimpleNamespace(id=user_id), db
    )

    assert response["status"] == "cancelled"
    db.execute.assert_not_awaited()


@pytest.mark.anyio
async def test_malformed_appointment_id_is_a_client_error():
    with pytest.raises(HTTPException) as error:
        await cancel_appointment(
            "not-a-uuid", SimpleNamespace(id=uuid.uuid4()), AsyncMock()
        )
    assert error.value.status_code == 422


# --- accounts -------------------------------------------------------------


def test_adding_a_catalog_medicine_requires_an_admin():
    app.dependency_overrides[get_db] = lambda: AsyncMock()
    try:
        response = TestClient(app).post(
            "/api/v1/medicines/",
            json={"brand_name": "Fake", "generic_name": "Fake"},
        )
    finally:
        app.dependency_overrides.clear()
    assert response.status_code == 401


def test_registration_requires_eight_characters():
    with pytest.raises(ValidationError):
        UserCreate(
            email="a@example.com", phone_number="01712345678", password="short"
        )


@pytest.mark.anyio
async def test_password_change_ends_older_sessions():
    user = SimpleNamespace(
        id=uuid.uuid4(), is_active=True, password_hash="old-hash"
    )
    db = AsyncMock()
    db.execute.return_value = SimpleNamespace(scalar_one_or_none=lambda: user)

    def credentials(claims):
        return SimpleNamespace(
            scheme="Bearer",
            credentials=create_access_token({"sub": str(user.id), **claims}),
        )

    token = credentials({"pwd": password_fingerprint("old-hash")})
    legacy = credentials({})
    assert await get_current_user(token, db) is user

    user.password_hash = "new-hash"
    with pytest.raises(HTTPException) as error:
        await get_current_user(token, db)
    assert error.value.status_code == 401
    assert await get_current_user(legacy, db) is user


@pytest.mark.anyio
async def test_repeated_wrong_passwords_are_blocked():
    user = SimpleNamespace(
        id=uuid.uuid4(),
        is_active=True,
        password_hash=get_password_hash("right-password"),
        role=SimpleNamespace(name="patient"),
    )
    db = AsyncMock()
    db.execute.return_value = SimpleNamespace(scalar_one_or_none=lambda: user)
    wrong = LoginRequest(email="a@example.com", password="wrong-password")

    for _ in range(auth.login_failures.limit):
        with pytest.raises(HTTPException) as error:
            await auth.login(wrong, db)
        assert error.value.status_code == 401
    with pytest.raises(HTTPException) as error:
        await auth.login(wrong, db)

    assert error.value.status_code == 429
    assert "Retry-After" in error.value.headers


def test_rate_limit_key_ignores_addresses_supplied_by_the_caller():
    request = SimpleNamespace(
        headers={"x-forwarded-for": "1.1.1.1, 203.0.113.9"}, client=None
    )
    assert client_ip(request) == "203.0.113.9"


def test_rate_limit_window_expires(monkeypatch):
    from app.core import rate_limit

    now = [100.0]
    monkeypatch.setattr(rate_limit.time, "monotonic", lambda: now[0])
    limiter = SlidingWindowLimiter(limit=1, window_seconds=10)
    limiter.hit("key")
    with pytest.raises(HTTPException):
        limiter.hit("key")
    now[0] += 11
    limiter.hit("key")


@pytest.mark.anyio
async def test_one_time_code_is_not_logged_in_production(monkeypatch, caplog):
    monkeypatch.setattr(email_module.settings, "SMTP_PASSWORD", "")
    monkeypatch.setattr(email_module.settings, "DEBUG", False)
    monkeypatch.setattr(email_module, "sys", SimpleNamespace(modules={}))
    monkeypatch.setattr(email_module, "os", SimpleNamespace(getenv=lambda _: None))

    assert await email_module.send_otp_email("otp@example.com", "481205") is False
    assert "481205" not in caplog.text


# --- medicine passport ----------------------------------------------------


def test_self_signed_medicine_passport_is_not_trusted():
    import base64
    import json

    import nacl.signing

    attacker = nacl.signing.SigningKey.generate()
    payload = {"brand": "Napa", "issuer": "Someone"}
    signature = attacker.sign(json.dumps(payload, sort_keys=True).encode()).signature
    valid, _ = verify_medicine_passport_signature(
        payload,
        base64.b64encode(signature).decode(),
        base64.b64encode(bytes(attacker.verify_key)).decode(),
    )
    assert valid is False

    sample = generate_signed_medicine_passport("Napa", "B", "2028-01-01", "S")
    valid, _ = verify_medicine_passport_signature(
        sample["payload"], sample["signature_b64"], DEMO_PUBLIC_KEY_B64
    )
    assert valid is True


# --- triage ---------------------------------------------------------------


@pytest.mark.parametrize(
    "text",
    [
        "I have chest pain",
        "tightness in my chest",
        "বুকে ব্যথা করছে",
        "বুকে প্রচণ্ড ব্যথা",
        "শ্বাসকষ্ট হচ্ছে",
        "shortness of breath since morning",
        "I think it is a heart attack",
        "coughing up blood",
        "রক্ত বমি হচ্ছে",
        "সাপে কেটেছে",
        "took an overdose of tablets",
        "I want to kill myself",
        "আত্মহত্যা করতে ইচ্ছে করছে",
        "I can’t breathe",
        "কথা জ\u09dcি\u09dfে যাচ্ছে",
        "pregnant and bleeding",
    ],
)
def test_red_flags_are_always_emergencies(text):
    assert assess_symptoms(text)["triage_category"] == "emergency"
    assert health_chat_service._triage(text)[1] is True


@pytest.mark.parametrize(
    "text",
    [
        "I have a mild fever",
        "সর্দি ও কাশি",
        "বুক জ্বালা করে",
        "ওষুধের বিষয়ে জানতে চাই",
        "food poisoning last week",
    ],
)
def test_common_complaints_are_not_forced_to_emergency(text):
    assert health_chat_service._triage(text)[1] is False


@pytest.mark.anyio
async def test_health_chat_falls_back_when_the_ai_service_fails(monkeypatch):
    monkeypatch.setattr(health_chat_service.settings, "GEMINI_API_KEY", "configured")
    for name in ("_find_medicines", "_find_doctors"):
        monkeypatch.setattr(health_chat_service, name, AsyncMock(return_value=[]))
    monkeypatch.setattr(
        health_chat_service,
        "_gemini_answer",
        AsyncMock(side_effect=HTTPException(503, "down")),
    )

    response = await health_chat_service.answer_health_chat(
        "I have a fever", AsyncMock()
    )

    assert "cannot diagnose" in response["answer"]
