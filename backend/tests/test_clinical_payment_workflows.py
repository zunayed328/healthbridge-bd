import sys
import uuid
from decimal import Decimal
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import AsyncMock, Mock

import pytest
from fastapi import HTTPException
from pydantic import ValidationError

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.api.v1.doctors import create_my_doctor_profile
from app.api.v1.payments import init_sslcommerz_payment, simulate_sandbox_payment
from app.api.v1.prescriptions import create_prescription
from app.models.payment import PaymentTransaction
from app.schemas.clinical import (
    DoctorProfileCreate,
    PrescriptionCreate,
    PrescriptionItemCreate,
)
from app.schemas.payments import PaymentInitRequest, SandboxPaymentComplete
from app.services import health_chat_service


class _Result:
    def __init__(self, value=None, values=None):
        self.value = value
        self.values = values or []

    def scalar_one_or_none(self):
        return self.value

    def scalars(self):
        return SimpleNamespace(all=lambda: self.values)


@pytest.mark.anyio
async def test_emergency_triage_never_calls_gemini(monkeypatch):
    monkeypatch.setattr(health_chat_service.settings, "GEMINI_API_KEY", "configured")
    monkeypatch.setattr(
        health_chat_service,
        "_find_medicines",
        AsyncMock(return_value=[]),
    )
    monkeypatch.setattr(
        health_chat_service,
        "_find_doctors",
        AsyncMock(return_value=[]),
    )
    gemini = AsyncMock(side_effect=AssertionError("Gemini must not run for emergencies"))
    monkeypatch.setattr(health_chat_service, "_gemini_answer", gemini)

    response = await health_chat_service.answer_health_chat(
        "I have chest pain and difficulty breathing",
        AsyncMock(),
    )

    assert response["emergency"] is True
    assert response["triage_category"] == "emergency"
    assert "999" in response["answer"]
    assert "এটি ডাক্তারের বিকল্প নয়" in response["disclaimer"]
    gemini.assert_not_awaited()


@pytest.mark.anyio
async def test_rule_fallback_gives_non_diagnostic_guidance_without_gemini(monkeypatch):
    monkeypatch.setattr(health_chat_service.settings, "GEMINI_API_KEY", "")
    monkeypatch.setattr(
        health_chat_service,
        "_find_medicines",
        AsyncMock(return_value=[]),
    )
    monkeypatch.setattr(
        health_chat_service,
        "_find_doctors",
        AsyncMock(return_value=[]),
    )

    response = await health_chat_service.answer_health_chat("I have a fever", AsyncMock())

    assert response["triage_category"] == "routine_review"
    assert response["emergency"] is False
    assert "cannot diagnose" in response["answer"]
    assert "%" not in response["answer"]


@pytest.mark.anyio
async def test_non_doctor_cannot_register_doctor_profile():
    db = AsyncMock()
    patient = SimpleNamespace(id=uuid.uuid4(), role=SimpleNamespace(name="patient"))

    with pytest.raises(HTTPException) as error:
        await create_my_doctor_profile(
            DoctorProfileCreate(
                bmdc_registration_number="self-reported",
                specialty="Medicine",
                qualifications="MBBS",
                chamber_address="Sample address",
                consultation_fee=500,
            ),
            patient,
            db,
        )

    assert error.value.status_code == 403
    db.scalar.assert_not_awaited()


@pytest.mark.anyio
async def test_doctor_profile_is_created_pending_admin_review():
    doctor = SimpleNamespace(id=uuid.uuid4(), role=SimpleNamespace(name="doctor"))
    db = AsyncMock()
    db.scalar.return_value = None
    db.add = Mock()
    db.refresh = AsyncMock()

    response = await create_my_doctor_profile(
        DoctorProfileCreate(
            bmdc_registration_number="self-reported",
            specialty="Medicine",
            qualifications="MBBS",
            chamber_address="Sample chamber",
            consultation_fee=500,
            available_time_slots=["Sun 09:00-12:00"],
        ),
        doctor,
        db,
    )

    profile = db.add.call_args.args[0]
    assert profile.verification_status == "pending_admin_review"
    assert response["verification_status"] == "pending_admin_review"
    assert "does not itself certify BMDC authenticity" in response["notice"]
    db.commit.assert_awaited_once()


@pytest.mark.anyio
async def test_unreviewed_doctor_cannot_issue_prescription():
    doctor = SimpleNamespace(id=uuid.uuid4(), role=SimpleNamespace(name="doctor"))
    profile = SimpleNamespace(verification_status="pending_admin_review")
    db = AsyncMock()
    db.scalar.return_value = profile

    with pytest.raises(HTTPException) as error:
        await create_prescription(
            PrescriptionCreate(
                patient_id=uuid.uuid4(),
                items=[
                    PrescriptionItemCreate(
                        medicine_id=uuid.uuid4(),
                        dosage_schedule="1+0+1",
                        duration_days=5,
                    )
                ],
            ),
            doctor,
            db,
        )

    assert error.value.status_code == 403
    assert "admin review" in error.value.detail
    db.execute.assert_not_awaited()
    db.commit.assert_not_awaited()


def test_prescription_schedule_rejects_implausible_daily_totals():
    with pytest.raises(ValidationError):
        PrescriptionItemCreate(
            medicine_id=uuid.uuid4(),
            dosage_schedule="9+0+9",
            duration_days=5,
        )


@pytest.mark.anyio
async def test_missing_gateway_credentials_use_explicit_sandbox_simulation(monkeypatch):
    from app.api.v1 import payments

    monkeypatch.setattr(payments.settings, "SSLCOMMERZ_STORE_ID", "")
    monkeypatch.setattr(payments.settings, "SSLCOMMERZ_STORE_PASSWD", "")
    user = SimpleNamespace(id=uuid.uuid4(), phone_number=None)
    target = SimpleNamespace(payment_status="unpaid", fee=450)
    db = AsyncMock()
    db.scalar.return_value = target
    payment_id = uuid.uuid4()

    def add_payment(payment):
        payment.id = payment_id

    db.add = Mock(side_effect=add_payment)

    response = await init_sslcommerz_payment(
        PaymentInitRequest(target_type="appointment", target_id=uuid.uuid4()),
        user,
        db,
    )

    assert response["mode"] == "sandbox_simulation"
    assert response["checkout_url"] is None
    assert response["notice"] == "Sandbox - demo, no real money."
    assert target.payment_status == "initiated"


@pytest.mark.anyio
async def test_cash_on_delivery_order_cannot_start_sslcommerz_payment():
    from app.api.v1.payments import init_sslcommerz_payment

    user = SimpleNamespace(id=uuid.uuid4(), phone_number=None)
    target = SimpleNamespace(
        payment_status="unpaid",
        payment_method="cod",
        total=450,
    )
    db = AsyncMock()
    db.scalar.return_value = target

    with pytest.raises(HTTPException) as error:
        await init_sslcommerz_payment(
            PaymentInitRequest(
                target_type="order",
                target_id=uuid.uuid4(),
            ),
            user,
            db,
        )

    assert error.value.status_code == 409
    assert "cash-on-delivery" in error.value.detail.lower()
    db.commit.assert_not_awaited()


@pytest.mark.anyio
async def test_live_charges_are_blocked_for_sample_doctor_appointments(monkeypatch):
    from app.api.v1 import payments

    monkeypatch.setattr(payments.settings, "SSLCOMMERZ_STORE_ID", "configured")
    monkeypatch.setattr(payments.settings, "SSLCOMMERZ_STORE_PASSWD", "configured")
    monkeypatch.setattr(payments.settings, "SSLCOMMERZ_IS_SANDBOX", False)
    user = SimpleNamespace(id=uuid.uuid4(), phone_number="01712345678")
    target = SimpleNamespace(payment_status="unpaid", fee=450)
    db = AsyncMock()
    db.scalar.return_value = target

    with pytest.raises(HTTPException) as error:
        await init_sslcommerz_payment(
            PaymentInitRequest(
                target_type="appointment",
                target_id=uuid.uuid4(),
            ),
            user,
            db,
        )

    assert error.value.status_code == 409
    assert "sample-doctor" in error.value.detail
    db.add.assert_not_called()
    db.commit.assert_not_awaited()


@pytest.mark.anyio
async def test_live_order_charges_require_a_verified_partner_pharmacy(monkeypatch):
    from app.api.v1 import payments

    monkeypatch.setattr(payments.settings, "SSLCOMMERZ_STORE_ID", "configured")
    monkeypatch.setattr(payments.settings, "SSLCOMMERZ_STORE_PASSWD", "configured")
    monkeypatch.setattr(payments.settings, "SSLCOMMERZ_IS_SANDBOX", False)
    user = SimpleNamespace(id=uuid.uuid4(), phone_number="01712345678")
    target = SimpleNamespace(
        payment_status="unpaid",
        total=450,
        pharmacy_id=uuid.uuid4(),
    )
    db = AsyncMock()
    db.scalar.return_value = target
    db.get.return_value = SimpleNamespace(is_verified=False)

    with pytest.raises(HTTPException) as error:
        await init_sslcommerz_payment(
            PaymentInitRequest(target_type="order", target_id=uuid.uuid4()),
            user,
            db,
        )

    assert error.value.status_code == 409
    assert "admin-verified partner pharmacy" in error.value.detail
    db.add.assert_not_called()
    db.commit.assert_not_awaited()


@pytest.mark.anyio
async def test_only_own_sandbox_payment_can_be_simulated_paid():
    from app.api.v1.payments import simulate_sandbox_payment

    user_id = uuid.uuid4()
    payment = PaymentTransaction(
        id=uuid.uuid4(),
        user_id=user_id,
        target_type="appointment",
        target_id=uuid.uuid4(),
        amount=Decimal("450.00"),
        tran_id="HB123",
        status="pending",
        mode="sandbox_simulation",
    )
    target = SimpleNamespace(payment_status="initiated")
    db = AsyncMock()
    db.scalar.side_effect = [payment, target]

    response = await simulate_sandbox_payment(
        SandboxPaymentComplete(result="success"),
        payment.id,
        SimpleNamespace(id=user_id),
        db,
    )

    assert response["status"] == "paid"
    assert response["notice"] == "Sandbox - demo, no real money."
    assert payment.status == target.payment_status == "paid"
    db.commit.assert_awaited_once()


@pytest.mark.anyio
async def test_payment_lookup_is_scoped_to_account():
    from app.api.v1.payments import get_payment_status

    db = AsyncMock()
    db.scalar.return_value = None
    with pytest.raises(HTTPException) as error:
        await get_payment_status(
            uuid.uuid4(),
            SimpleNamespace(id=uuid.uuid4()),
            db,
        )
    assert error.value.status_code == 404
