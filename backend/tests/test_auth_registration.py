import sys
import uuid
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import AsyncMock, Mock

import pytest
from fastapi import HTTPException
from fastapi.testclient import TestClient

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.core.config import settings
from app.core.database import get_db
from app.main import app
from app.api.v1.auth import register
from app.api.v1 import auth
from app.models.user import Role, User
from app.schemas.user import UserCreate


class _Result:
    def __init__(self, value):
        self.value = value

    def scalar_one_or_none(self):
        return self.value

    def scalar_one(self):
        return self.value


@pytest.fixture
def anyio_backend():
    return "asyncio"


@pytest.mark.anyio
async def test_registration_response_includes_the_patient_role(monkeypatch):
    role = Role(id=uuid.uuid4(), name="patient", description="Patient")
    db = AsyncMock()
    db.add = Mock()
    result_index = 0
    delivered = AsyncMock(return_value=True)
    monkeypatch.setattr(auth, "send_otp_email", delivered)

    async def execute(_):
        nonlocal result_index
        result_index += 1
        if result_index in (1, 2):
            return _Result(None)
        if result_index == 3:
            return _Result(role)
        return _Result(db.add.call_args.args[0])

    db.execute.side_effect = execute
    registered = await register(
        UserCreate(
            email="patient@example.com",
            full_name="Sample Patient",
            phone_number="01712345678",
            password="not-a-real-password",
        ),
        db,
    )
    db.execute.assert_awaited()
    assert db.execute.await_count == 4
    assert db.commit.await_count == 1
    assert registered.role is not None
    assert registered.role.name == "patient"
    assert registered.phone_number == "+8801712345678"
    assert registered.resend_after_seconds == settings.OTP_RESEND_COOLDOWN_SECONDS
    assert db.add.call_args.args[0].email_otp_hash
    delivered.assert_awaited_once()
    assert db.add.call_args.args[0].role is role


def test_registration_route_returns_json_with_cors_headers(monkeypatch):
    role = Role(id=uuid.uuid4(), name="patient", description="Patient")
    db = AsyncMock()
    db.add = Mock()
    result_index = 0
    monkeypatch.setattr(auth, "send_otp_email", AsyncMock(return_value=False))

    async def execute(_):
        nonlocal result_index
        result_index += 1
        if result_index in (1, 2):
            return _Result(None)
        if result_index == 3:
            return _Result(role)
        return _Result(db.add.call_args.args[0])

    db.execute.side_effect = execute
    app.dependency_overrides[get_db] = lambda: db
    origin = settings.CORS_ORIGINS.split(",")[0].strip()

    try:
        response = TestClient(app).post(
            "/api/v1/auth/register",
            headers={"Origin": origin},
            json={
                "email": "cors-patient@example.com",
                "full_name": "Sample Patient",
                "phone_number": "8801712345678",
                "password": "not-a-real-password",
            },
        )
    finally:
        app.dependency_overrides.pop(get_db, None)

    assert response.status_code == 201
    assert response.json()["role"]["name"] == "patient"
    assert response.json()["phone_number"] == "+8801712345678"
    assert "demo_code" not in response.json()
    assert response.headers["access-control-allow-origin"] == origin


@pytest.mark.parametrize(
    ("phone", "normalized"),
    [
        ("01712345678", "+8801712345678"),
        ("8801712345678", "+8801712345678"),
        ("+8801712345678", "+8801712345678"),
    ],
)
def test_registration_normalizes_valid_bangladesh_phone(phone, normalized):
    user = UserCreate(
        email="phone@example.com",
        phone_number=phone,
        password="not-a-real-password",
    )
    assert user.phone_number == normalized


@pytest.mark.parametrize("phone", ["01112345678", "0171234567", "+8801212345678"])
def test_registration_rejects_invalid_bangladesh_phone(phone):
    from pydantic import ValidationError

    with pytest.raises(ValidationError, match="Enter a valid Bangladesh mobile"):
        UserCreate(
            email="phone@example.com",
            phone_number=phone,
            password="not-a-real-password",
        )


@pytest.mark.anyio
async def test_registration_rejects_an_existing_normalized_phone():
    db = AsyncMock()
    db.add = Mock()
    db.execute.side_effect = [
        _Result(None),
        _Result(SimpleNamespace(id=uuid.uuid4())),
    ]

    with pytest.raises(HTTPException) as error:
        await register(
            UserCreate(
                email="another-patient@example.com",
                phone_number="01712345678",
                password="not-a-real-password",
            ),
            db,
        )

    assert error.value.status_code == 409
    assert "Phone number already registered" in error.value.detail
    db.add.assert_not_called()
    db.commit.assert_not_awaited()


def test_phone_number_has_a_database_unique_index():
    assert any(
        index.unique
        and [column.name for column in index.columns] == ["phone_number"]
        for index in User.__table__.indexes
    )
