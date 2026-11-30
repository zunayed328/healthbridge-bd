import sys
import uuid
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import AsyncMock, MagicMock

import pytest
from fastapi import HTTPException

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.api.v1.demo import (
    mark_all_notifications_read,
    mark_notification_read,
    notifications,
    unread_notification_count,
)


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
            user_id=user_id,
            title="Unread",
            message="Sample",
            category="health",
            time_label="now",
        ),
        SimpleNamespace(
            id=read_id,
            user_id=user_id,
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
    notification = SimpleNamespace(id=notification_id, user_id=user_id)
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


@pytest.mark.anyio
async def test_mark_all_reads_only_notifications_for_current_user():
    user_id = uuid.uuid4()
    notification_ids = [uuid.uuid4(), uuid.uuid4()]
    db = AsyncMock()
    db.add = MagicMock()
    db.execute.return_value = _Result(notification_ids)

    response = await mark_all_notifications_read(
        SimpleNamespace(id=user_id),
        db,
    )

    statement = db.execute.call_args.args[0]
    assert user_id in statement.compile().params.values()
    assert response == {"read_count": 2}
    assert all(
        call.args[0].user_id == user_id for call in db.add.call_args_list
    )


@pytest.mark.anyio
async def test_unread_count_query_is_scoped_to_current_user():
    user_id = uuid.uuid4()
    db = AsyncMock()
    db.scalar.return_value = 3

    response = await unread_notification_count(SimpleNamespace(id=user_id), db)

    statement = db.scalar.call_args.args[0]
    assert user_id in statement.compile().params.values()
    assert response == {"unread_count": 3}
