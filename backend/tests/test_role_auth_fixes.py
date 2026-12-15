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
    def __init__(self, value=None):
        self.value = value

    def scalar_one_or_none(self):
        return self.value

    def scalar_one(self):
        return self.value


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
async def test_ensure_default_pharmacy_provisions_verified_dhaka_pharmacy():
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
    assert pharmacy.is_verified is True
    assert float(pharmacy.latitude) == pytest.approx(23.8041)
    assert float(pharmacy.longitude) == pytest.approx(90.4152)
    db.commit.assert_awaited_once()


@pytest.mark.anyio
async def test_doctor_my_profile_auto_provisions_when_missing():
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
    db.commit.assert_awaited_once()
