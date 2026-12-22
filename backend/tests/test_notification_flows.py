import sys
import uuid
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import AsyncMock, MagicMock

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.api.v1.demo import AppointmentCreate, SosAccept, accept_sos, create_appointment
from app.api.v1.inventory import _notify_stock_subscribers, request_stock_notification
from app.models.design_batch2 import DemoNotification, NotifyMeRequest


class _Scalars:
    def __init__(self, values):
        self.values = values

    def all(self):
        return self.values


class _Result:
    def __init__(self, values):
        self.values = values

    def scalars(self):
        return _Scalars(self.values)

    def scalar_one_or_none(self):
        return self.values


@pytest.fixture
def anyio_backend():
    return "asyncio"


@pytest.mark.anyio
async def test_booking_creates_notification_for_booking_user():
    user_id = uuid.uuid4()
    doctor = SimpleNamespace(
        id=uuid.uuid4(),
        fee=500,
        name="Sample doctor",
        specialty="General",
    )
    db = AsyncMock()
    db.add = MagicMock()
    db.get.return_value = doctor
    slot = SimpleNamespace(is_booked=False)
    db.execute.side_effect = [
        None,
        _Result(slot),
    ]

    await create_appointment(
        AppointmentCreate(
            doctor_id=str(doctor.id),
            date="2026-12-01",
            time="10:30 AM",
            consultation_type="video",
        ),
        SimpleNamespace(id=user_id),
        db,
    )

    notifications = [
        call.args[0]
        for call in db.add.call_args_list
        if isinstance(call.args[0], DemoNotification)
    ]
    assert len(notifications) == 1
    assert notifications[0].user_id == user_id
    assert notifications[0].category == "appointment"


@pytest.mark.anyio
async def test_accepted_sos_creates_notification_for_alert_owner_once():
    owner_id = uuid.uuid4()
    alert = SimpleNamespace(
        id=uuid.uuid4(),
        user_id=owner_id,
        status="open",
    )
    response = SimpleNamespace(status="notified")
    db = AsyncMock()
    db.add = MagicMock()
    pharmacist_id = uuid.uuid4()
    pharmacy = SimpleNamespace(id=uuid.uuid4(), owner_id=pharmacist_id)
    db.get.side_effect = [pharmacy, alert]
    db.execute.return_value = _Result(response)

    await accept_sos(
        str(alert.id),
        SosAccept(pharmacy_id=str(pharmacy.id)),
        SimpleNamespace(id=pharmacist_id),
        db,
    )

    notifications = [
        call.args[0]
        for call in db.add.call_args_list
        if isinstance(call.args[0], DemoNotification)
    ]
    assert len(notifications) == 1
    assert notifications[0].user_id == owner_id


@pytest.mark.anyio
async def test_stock_available_notifies_only_active_subscribers():
    user_id = uuid.uuid4()
    request = SimpleNamespace(user_id=user_id, is_active=True)
    medicine = SimpleNamespace(id=uuid.uuid4(), brand_name="Sample medicine")
    db = AsyncMock()
    db.add = MagicMock()
    db.execute.return_value = _Result([request])

    count = await _notify_stock_subscribers(db, medicine)

    notification = db.add.call_args.args[0]
    assert count == 1
    assert request.is_active is False
    assert isinstance(notification, DemoNotification)
    assert notification.user_id == user_id
    assert notification.category == "stock"


@pytest.mark.anyio
async def test_notify_me_request_is_saved_for_current_user():
    user_id = uuid.uuid4()
    medicine_id = uuid.uuid4()
    medicine = SimpleNamespace(id=medicine_id)
    db = AsyncMock()
    db.add = MagicMock()
    db.execute.side_effect = [_Result(medicine), _Result(None)]

    response = await request_stock_notification(
        medicine_id,
        SimpleNamespace(id=user_id),
        db,
    )

    request = db.add.call_args.args[0]
    assert isinstance(request, NotifyMeRequest)
    assert request.user_id == user_id
    assert request.medicine_id == medicine_id
    assert response["is_active"] is True
    db.commit.assert_awaited_once()
