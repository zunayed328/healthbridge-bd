import sys
import uuid
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import AsyncMock
from sqlalchemy.dialects import postgresql

import pytest
from fastapi import HTTPException

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.api.v1.demo import (
    AppointmentCreate,
    FamilyMemberCreate,
    RecordCreate,
    create_appointment,
    create_family_member,
    create_record,
    delete_family_member,
    list_family_members,
)
from app.api.v1.inventory import update_pharmacy_inventory
from app.api.v1.pharmacy_owner import (
    _owned_pharmacy,
    accept_owner_sos,
    get_dashboard,
)
from app.models.owner_features import FamilyMember
from app.schemas.inventory import InventoryUpdateRequest, StockStatus
from app.core.pharmacy_metrics import increment_pharmacy_metric


class _Scalars:
    def __init__(self, values):
        self.values = values

    def all(self):
        return self.values


class _Result:
    def __init__(self, value=None, values=None):
        self.value = value
        self.values = values or []

    def scalar_one_or_none(self):
        return self.value

    def scalars(self):
        return _Scalars(self.values)


@pytest.fixture
def anyio_backend():
    return "asyncio"


@pytest.mark.anyio
async def test_booking_a_slot_twice_returns_conflict():
    doctor_id = uuid.uuid4()
    doctor = SimpleNamespace(id=doctor_id, name="Sample doctor", fee=500)
    db = AsyncMock()
    db.get.return_value = doctor
    db.execute.side_effect = [
        None,
        _Result(SimpleNamespace(is_booked=True)),
    ]

    with pytest.raises(HTTPException) as error:
        await create_appointment(
            AppointmentCreate(
                doctor_id=str(doctor_id),
                date="2026-12-02",
                time="10:30 AM",
                consultation_type="video",
            ),
            SimpleNamespace(id=uuid.uuid4()),
            db,
        )

    assert error.value.status_code == 409
    db.commit.assert_not_awaited()


@pytest.mark.anyio
async def test_family_member_creation_is_scoped_to_current_user():
    user_id = uuid.uuid4()
    db = AsyncMock()
    db.add = lambda member: setattr(db, "added_member", member)

    await create_family_member(
        FamilyMemberCreate(name="Sample family member", relationship="Parent"),
        SimpleNamespace(id=user_id),
        db,
    )

    assert isinstance(db.added_member, FamilyMember)
    assert db.added_member.user_id == user_id
    db.commit.assert_awaited_once()


@pytest.mark.anyio
async def test_medicine_reminder_periods_are_saved_with_user_record():
    user_id = uuid.uuid4()
    db = AsyncMock()
    db.add = lambda record: setattr(db, "added_record", record)

    await create_record(
        RecordCreate(
            record_type="medicine",
            title="Sample medicine",
            morning=True,
            noon=False,
            night=True,
        ),
        SimpleNamespace(id=user_id),
        db,
    )

    assert db.added_record.user_id == user_id
    assert db.added_record.morning is True
    assert db.added_record.noon is False
    assert db.added_record.night is True
    db.commit.assert_awaited_once()


@pytest.mark.anyio
async def test_family_list_filters_to_current_user():
    user_id = uuid.uuid4()
    db = AsyncMock()
    db.execute.return_value = _Result(values=[])

    response = await list_family_members(SimpleNamespace(id=user_id), db)

    assert response["members"] == []
    statement = db.execute.await_args.args[0]
    assert user_id in statement.compile().params.values()


@pytest.mark.anyio
async def test_family_delete_hides_another_users_member():
    member = SimpleNamespace(user_id=uuid.uuid4())
    db = AsyncMock()
    db.get.return_value = member

    with pytest.raises(HTTPException) as error:
        await delete_family_member(
            uuid.uuid4(),
            SimpleNamespace(id=uuid.uuid4()),
            db,
        )

    assert error.value.status_code == 404
    db.delete.assert_not_awaited()


@pytest.mark.anyio
async def test_patient_cannot_open_pharmacy_owner_dashboard():
    db = AsyncMock()
    patient = SimpleNamespace(role=SimpleNamespace(name="patient"))

    with pytest.raises(HTTPException) as error:
        await get_dashboard(patient, db)

    assert error.value.status_code == 403
    db.execute.assert_not_awaited()


@pytest.mark.anyio
async def test_patient_cannot_accept_owner_sos():
    db = AsyncMock()
    patient = SimpleNamespace(role=SimpleNamespace(name="patient"))

    with pytest.raises(HTTPException) as error:
        await accept_owner_sos(uuid.uuid4(), patient, db)

    assert error.value.status_code == 403
    db.execute.assert_not_awaited()


@pytest.mark.anyio
async def test_pharmacy_owner_cannot_open_an_unassigned_pharmacy_dashboard():
    user = SimpleNamespace(id=uuid.uuid4(), role=SimpleNamespace(name="pharmacy"))
    db = AsyncMock()
    db.execute.return_value = _Result(value=None)

    with pytest.raises(HTTPException) as error:
        await _owned_pharmacy(db, user)

    assert error.value.status_code == 404
    statement = db.execute.await_args.args[0]
    assert user.id in statement.compile().params.values()


@pytest.mark.anyio
async def test_pharmacy_role_cannot_update_another_pharmacy_stock():
    user_id = uuid.uuid4()
    pharmacy = SimpleNamespace(id=uuid.uuid4(), owner_id=uuid.uuid4())
    db = AsyncMock()
    db.execute.return_value = _Result(value=pharmacy)
    current_user = SimpleNamespace(
        id=user_id,
        role=SimpleNamespace(name="pharmacy"),
    )

    with pytest.raises(HTTPException) as error:
        await update_pharmacy_inventory(
            pharmacy.id,
            InventoryUpdateRequest(
                medicine_id=uuid.uuid4(),
                stock_status=StockStatus.IN_STOCK,
            ),
            db,
            current_user,
        )

    assert error.value.status_code == 403
    db.commit.assert_not_awaited()


@pytest.mark.anyio
async def test_pharmacy_daily_metric_uses_atomic_database_upsert():
    pharmacy_id = uuid.uuid4()
    db = AsyncMock()

    await increment_pharmacy_metric(db, pharmacy_id, "views")

    statement = db.execute.await_args.args[0]
    compiled = statement.compile(dialect=postgresql.dialect())
    assert compiled.params["pharmacy_id"] == pharmacy_id
    assert compiled.params["views"] == 1
    assert compiled.params["searches"] == 0
    assert compiled.params["sos"] == 0
