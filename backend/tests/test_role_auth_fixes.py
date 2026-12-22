import sys
import uuid
from datetime import datetime, timedelta, timezone
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import AsyncMock, Mock

import pytest
from fastapi import HTTPException

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.api.v1 import auth
from app.api.v1.auth import OtpVerifyRequest, _otp_hash, login, register, verify_otp
from app.api.v1.pharmacies import _require_pharmacy_role
from app.api.v1.pharmacy_owner import _owned_pharmacy
from app.core.security import get_password_hash
from app.models.user import Role
from app.schemas.user import LoginRequest, UserCreate


class _Result:
    def __init__(self, value=None, values=None):
        self.value = value
        self.values = values or []

    def scalar_one_or_none(self):
        return self.value

    def scalar_one(self):
        return self.value

    def scalars(self):
        return SimpleNamespace(all=lambda: self.values)


@pytest.fixture
def anyio_backend():
    return "asyncio"


@pytest.mark.anyio
@pytest.mark.parametrize(
    ("requested_role", "saved_role_name"),
    [
        ("doctor", "doctor"),
        ("pharmacy", "pharmacy_owner"),
        ("pharmacy_owner", "pharmacy_owner"),
        ("patient", "patient"),
    ],
)
async def test_register_preserves_selected_role_and_normalizes_pharmacy(
    monkeypatch,
    requested_role,
    saved_role_name,
):
    role_obj = Role(id=uuid.uuid4(), name=saved_role_name, description=saved_role_name)
    db = AsyncMock()
    db.add = Mock()
    monkeypatch.setattr(auth, "send_otp_email", AsyncMock(return_value=True))

    call_count = 0

    async def execute(_):
        nonlocal call_count
        call_count += 1
        if call_count in (1, 2):
            return _Result(None)
        if call_count == 3:
            return _Result(role_obj)
        return _Result(db.add.call_args.args[0])

    db.execute.side_effect = execute

    registered = await register(
        UserCreate(
            email=f"{saved_role_name}@example.com",
            full_name="Role User",
            phone_number="01712345678",
            password="password123",
            role=requested_role,
        ),
        db,
    )

    assert registered.role is not None
    assert registered.role.name == saved_role_name
    assert db.add.call_args.args[0].role_id == role_obj.id


@pytest.mark.anyio
async def test_verify_otp_never_overwrites_non_patient_role():
    role_obj = SimpleNamespace(name="pharmacy_owner")
    code = "123456"
    email = "owner@example.com"
    user = SimpleNamespace(
        email=email,
        role_id=uuid.uuid4(),
        role=role_obj,
        is_verified=False,
        email_otp_hash=_otp_hash(email, code),
        email_otp_expires_at=datetime.now(timezone.utc) + timedelta(minutes=10),
        email_otp_last_sent_at=datetime.now(timezone.utc),
        email_otp_attempts=0,
    )
    db = AsyncMock()
    db.scalar.return_value = user

    result = await verify_otp(OtpVerifyRequest(email=email, code=code), db)

    assert result == {"verified": True}
    assert user.role.name == "pharmacy_owner"


@pytest.mark.anyio
async def test_login_returns_true_role_and_protects_admin():
    patient_user = SimpleNamespace(
        id=uuid.uuid4(),
        email="patient@example.com",
        password_hash=get_password_hash("secret123"),
        is_active=True,
        role=SimpleNamespace(name="patient"),
    )
    doctor_user = SimpleNamespace(
        id=uuid.uuid4(),
        email="doctor@example.com",
        password_hash=get_password_hash("secret123"),
        is_active=True,
        role=SimpleNamespace(name="doctor"),
    )
    db = AsyncMock()
    db.execute.side_effect = [
        _Result(doctor_user),
        _Result(patient_user),
        _Result(patient_user),
    ]

    doctor_token = await login(
        LoginRequest(email="doctor@example.com", password="secret123", role="doctor"),
        db,
    )
    assert doctor_token["role"] == "doctor"

    # Patient logging in even if client sent a non-admin role receives their true role
    patient_token = await login(
        LoginRequest(email="patient@example.com", password="secret123", role="doctor"),
        db,
    )
    assert patient_token["role"] == "patient"

    # Non-admin requesting admin login is strictly rejected
    with pytest.raises(HTTPException) as error:
        await login(
            LoginRequest(email="patient@example.com", password="secret123", role="admin"),
            db,
        )
    assert error.value.status_code == 403


@pytest.mark.anyio
async def test_pharmacy_endpoints_accept_both_pharmacy_and_pharmacy_owner():
    for role_name in ("pharmacy", "pharmacy_owner"):
        user = SimpleNamespace(
            id=uuid.uuid4(),
            is_active=True,
            role=SimpleNamespace(name=role_name),
        )
        _require_pharmacy_role(user)
        pharmacy = SimpleNamespace(id=uuid.uuid4(), owner_id=user.id, is_active=True)
        db = AsyncMock()
        db.execute.return_value = _Result(pharmacy)
        assert await _owned_pharmacy(db, user) is pharmacy


@pytest.mark.anyio
async def test_ensure_default_pharmacy_is_unverified_and_located_in_mirpur_1():
    from app.api.v1.pharmacy_owner import ensure_default_pharmacy

    user = SimpleNamespace(
        id=uuid.uuid4(),
        full_name="Karim Uddin",
        phone_number="+8801712345678",
        role=SimpleNamespace(name="pharmacy_owner"),
    )
    db = AsyncMock()
    db.add = Mock()
    db.refresh = AsyncMock()
    db.execute.return_value = _Result(None)

    pharmacy = await ensure_default_pharmacy(db, user)

    assert pharmacy.owner_id == user.id
    assert pharmacy.name == "Karim Uddin's Pharmacy"
    assert pharmacy.is_verified is False
    assert float(pharmacy.latitude) == pytest.approx(23.7985)
    assert float(pharmacy.longitude) == pytest.approx(90.3537)
    db.commit.assert_awaited_once()


@pytest.mark.anyio
async def test_new_doctor_profile_awaits_review_without_invented_credentials():
    from app.api.v1.doctors import get_my_doctor_profile

    user = SimpleNamespace(
        id=uuid.uuid4(),
        full_name="Dr. Rahman",
        role=SimpleNamespace(name="doctor"),
    )
    db = AsyncMock()
    db.scalar.return_value = None
    db.add = Mock()
    db.refresh = AsyncMock()

    payload = await get_my_doctor_profile(user, db)

    assert payload["user_id"] == str(user.id)
    assert payload["verification_status"] == "pending_admin_review"
    assert payload["is_verified"] is False
    assert payload["bmdc_number"] == ""
    assert payload["specialty"] == "Not provided"
    assert payload["qualifications"] == "Not provided"
    assert payload["experience_years"] == 0
    db.commit.assert_awaited_once()


@pytest.mark.anyio
async def test_doctor_appointments_and_clinical_prescriptions_workflow():
    from app.api.v1.doctors import (
        ensure_doctor_seeded_appointments,
        update_doctor_appointment_status,
    )
    from app.api.v1.clinical import issue_clinical_prescription
    from app.models.clinical import DoctorAppointment
    from app.schemas.clinical import (
        ClinicalPrescriptionCreate,
        ClinicalPrescriptionItemCreate,
        DoctorAppointmentStatusUpdate,
    )

    doctor_user = SimpleNamespace(
        id=uuid.uuid4(),
        full_name="Dr. Sultana",
        role=SimpleNamespace(name="doctor"),
    )
    profile = SimpleNamespace(
        id=uuid.uuid4(),
        user_id=doctor_user.id,
        verification_status="admin_approved",
        bmdc_registration_number="self-reported",
    )
    patient_user = SimpleNamespace(
        id=uuid.uuid4(),
        full_name="Rahim Mia",
        email="rahim@example.com",
        is_active=True,
        role=SimpleNamespace(name="patient"),
    )
    med = SimpleNamespace(
        id=uuid.uuid4(),
        brand_name="Napa",
        generic_name="Paracetamol",
        dosage_form="Tablet",
        is_active=True,
    )

    db = AsyncMock()
    db.add = Mock()
    db.scalar.return_value = 0

    seeded = await ensure_doctor_seeded_appointments(db, profile)
    assert seeded == 3
    samples = [call.args[0] for call in db.add.call_args_list]
    assert all(isinstance(row, DoctorAppointment) for row in samples)
    assert all(row.patient_id is None for row in samples)
    assert all(row.patient_email is None for row in samples)
    assert all("Sample" in row.patient_name for row in samples)
    db.execute.assert_not_awaited()  # real accounts are never looked up

    appt = SimpleNamespace(
        id=uuid.uuid4(),
        doctor_profile_id=profile.id,
        patient_id=patient_user.id,
        patient_name="Rahim Mia",
        patient_email="rahim@example.com",
        patient_age_gender="34 yrs · Male",
        chief_complaint="High fever & body ache for 2 days",
        appointment_date="2026-12-16",
        time_slot="10:30 AM",
        consultation_type="in_person",
        status="pending",
        created_at=None,
    )
    db2 = AsyncMock()
    db2.scalar.side_effect = [profile, appt]
    updated = await update_doctor_appointment_status(
        appt.id,
        DoctorAppointmentStatusUpdate(status="confirmed"),
        doctor_user,
        db2,
    )
    assert updated["status"] == "confirmed"

    db3 = AsyncMock()
    db3.add = Mock()
    db3.scalar.side_effect = [profile, appt]
    db3.get.side_effect = [patient_user, med]
    rx = await issue_clinical_prescription(
        ClinicalPrescriptionCreate(
            patient_id=patient_user.id,
            appointment_id=appt.id,
            diagnosis="Viral Fever",
            advice="Drink plenty of fluids and rest.",
            items=[
                ClinicalPrescriptionItemCreate(
                    medicine_id=med.id,
                    dosage_schedule="1+0+1",
                    duration_days=5,
                    meal_timing="খাবারের পর · After meal",
                )
            ],
        ),
        doctor_user,
        db3,
    )
    assert rx["diagnosis"] == "Viral Fever"
    assert rx["items"][0]["brand_name"] == "Napa"
    assert "After meal" in rx["items"][0]["instructions"]
    assert appt.status == "completed"


@pytest.mark.anyio
async def test_ensure_pharmacy_seeded_inventory_seeds_500_medicines_orders_and_metrics():
    from app.api.v1.pharmacy_owner import ensure_pharmacy_seeded_inventory
    from app.models.design_batch2 import MedicineOrder
    from app.models.owner_features import PharmacyDailyMetric

    pharmacy = SimpleNamespace(id=uuid.uuid4(), name="Jamil's Pharmacy")
    owner_id = uuid.uuid4()

    priority_meds = [
        SimpleNamespace(id=uuid.uuid4(), brand_name="Napa", mrp=12.0),
        SimpleNamespace(id=uuid.uuid4(), brand_name="Seclo", mrp=60.0),
    ]
    catalog_meds = [
        SimpleNamespace(id=uuid.uuid4(), brand_name=f"Brand-{i:03d}", mrp=10.0 + i)
        for i in range(550)
    ]

    db = AsyncMock()
    db.add = Mock()
    db.add_all = Mock()
    db.scalar.side_effect = [0, 0]  # inv_count = 0, order_count = 0
    db.execute.side_effect = [
        _Result(values=priority_meds),
        _Result(values=catalog_meds),
        _Result(value=None),  # no metric yet
    ]

    seeded_count = await ensure_pharmacy_seeded_inventory(db, pharmacy, owner_id)

    assert seeded_count == 500
    inserted_inventory = db.add_all.call_args.args[0]
    assert len(inserted_inventory) == 500
    assert len({row.medicine_id for row in inserted_inventory}) == 500
    assert all(row.is_available is True for row in inserted_inventory)
    low_stock = [row for row in inserted_inventory if row.stock_status == "low_stock"]
    assert len(low_stock) == 15
    assert all(15 <= row.quantity < 20 for row in low_stock)
    assert all(15 <= row.quantity <= 450 for row in inserted_inventory)

    added_objects = [call.args[0] for call in db.add.call_args_list]
    orders = [obj for obj in added_objects if isinstance(obj, MedicineOrder)]
    metrics = [obj for obj in added_objects if isinstance(obj, PharmacyDailyMetric)]
    assert len(orders) == 4
    assert {order.user_id for order in orders} == {owner_id}
    assert all(order.contact_phone is None for order in orders)
    assert {order.status for order in orders} == {"placed", "ready", "delivered"}
    assert len(metrics) == 1
    assert metrics[0].views > 0
    assert metrics[0].searches > 0
    assert metrics[0].orders == 4
    db.commit.assert_awaited_once()
