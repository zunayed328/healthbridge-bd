import sys
import uuid
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import AsyncMock

import pytest
from fastapi import HTTPException

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.api.v1.demo import mark_notification_read, notifications


@pytest.fixture
def anyio_backend():
    return "asyncio"


class _Scalars:
    def __init__(self, values):
        self.values = values

    def all(self):
        return self.values

    def scalar_one_or_none(self):
        return self.values


class _Result:
    def __init__(self, values):
        self.values = values

    def scalars(self):
        return _Scalars(self.values)

    def scalar_one_or_none(self):
        return self.values


@pytest.mark.anyio
async def test_notifications_include_per_user_read_state():
    user_id = uuid.uuid4()
    unread_id = uuid.uuid4()
    read_id = uuid.uuid4()
    rows = [
        SimpleNamespace(
            id=unread_id,
            title="Unread",
            message="Sample",
            category="health",
            time_label="now",
        ),
        SimpleNamespace(
            id=read_id,
            title="Read",
            message="Sample",
            category="health",
            time_label="now",
        ),
    ]
    db = AsyncMock()
    db.execute.side_effect = [_Result(rows), _Result([read_id])]

    response = await notifications(SimpleNamespace(id=user_id), db)

    assert [item["is_read"] for item in response["notifications"]] == [
        False,
        True,
    ]


@pytest.mark.anyio
async def test_mark_notification_read_is_idempotent():
    user_id = uuid.uuid4()
    notification_id = uuid.uuid4()
    notification = SimpleNamespace(id=notification_id, user_id=None)
    db = AsyncMock()
    db.get.return_value = notification
    db.execute.return_value = _Result(SimpleNamespace(id=uuid.uuid4()))

    response = await mark_notification_read(
        notification_id,
        SimpleNamespace(id=user_id),
        db,
    )

    assert response == {"id": notification_id, "is_read": True}
    db.add.assert_not_called()
    db.commit.assert_not_awaited()


@pytest.mark.anyio
async def test_user_cannot_mark_another_users_notification_read():
    db = AsyncMock()
    db.get.return_value = SimpleNamespace(
        id=uuid.uuid4(),
        user_id=uuid.uuid4(),
    )

    with pytest.raises(HTTPException) as error:
        await mark_notification_read(
            uuid.uuid4(),
            SimpleNamespace(id=uuid.uuid4()),
            db,
        )

    assert error.value.status_code == 404
    db.execute.assert_not_awaited()
