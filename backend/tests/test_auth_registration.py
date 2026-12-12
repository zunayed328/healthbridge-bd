import sys
import uuid
from pathlib import Path
from unittest.mock import AsyncMock, Mock

import pytest
from fastapi.testclient import TestClient

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.core.config import settings
from app.core.database import get_db
from app.main import app
from app.api.v1.auth import register
from app.models.user import Role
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
async def test_registration_response_includes_the_patient_role():
    role = Role(id=uuid.uuid4(), name="patient", description="Patient")
    db = AsyncMock()
    db.add = Mock()
    result_index = 0

    async def execute(_statement):
        nonlocal result_index
        result_index += 1
        if result_index == 1:
            return _Result(None)
        if result_index == 2:
            return _Result(role)
        return _Result(db.add.call_args.args[0])

    db.execute.side_effect = execute
    registered = await register(
        UserCreate(
            email="patient@example.com",
            full_name="Sample Patient",
            password="not-a-real-password",
        ),
        db,
    )
    db.execute.assert_awaited()
    assert db.execute.await_count == 3
    assert db.commit.await_count == 1
    assert registered.role is not None
    assert registered.role.name == "patient"
    assert db.add.call_args.args[0].role is role


def test_registration_route_returns_json_with_cors_headers():
    role = Role(id=uuid.uuid4(), name="patient", description="Patient")
    db = AsyncMock()
    db.add = Mock()
    result_index = 0

    async def execute(_statement):
        nonlocal result_index
        result_index += 1
        if result_index == 1:
            return _Result(None)
        if result_index == 2:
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
                "password": "not-a-real-password",
            },
        )
    finally:
        app.dependency_overrides.pop(get_db, None)

    assert response.status_code == 201
    assert response.json()["role"]["name"] == "patient"
    assert response.headers["access-control-allow-origin"] == origin
