import sys
import uuid
from pathlib import Path
from unittest.mock import AsyncMock, Mock

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.api.v1.auth import register
from app.models.user import Role
from app.schemas.user import UserCreate


class _Result:
    def __init__(self, value):
        self.value = value

    def scalar_one_or_none(self):
        return self.value


@pytest.fixture
def anyio_backend():
    return "asyncio"


@pytest.mark.anyio
async def test_registration_response_includes_the_patient_role():
    role = Role(id=uuid.uuid4(), name="patient", description="Patient")
    db = AsyncMock()
    db.execute.side_effect = [_Result(None), _Result(role)]
    db.add = Mock()

    registered = await register(
        UserCreate(
            email="patient@example.com",
            full_name="Sample Patient",
            password="not-a-real-password",
        ),
        db,
    )
    assert registered.role is not None
    assert registered.role.name == "patient"
    assert db.add.call_args.args[0].role is role
