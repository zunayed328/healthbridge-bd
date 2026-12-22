"""SOS alerts go to the nearest pharmacies that can act on them."""

import uuid
from datetime import datetime, timezone
from types import SimpleNamespace
from unittest.mock import AsyncMock, Mock

import pytest
from sqlalchemy.dialects import postgresql

from app.api.v1 import demo, pharmacy_owner
from app.models.design_batch2 import DemoNotification, SosAlert, SosResponse
from app.services import sos_routing

HERE = (23.7985, 90.3537)


@pytest.fixture
def anyio_backend():
    return "asyncio"


def _pharmacy(name, north=0.0, owner=False, located=True):
    return SimpleNamespace(
        id=uuid.uuid4(),
        name=name,
        area="Mirpur",
        phone=None,
        owner_id=uuid.uuid4() if owner else None,
        latitude=HERE[0] + north if located else None,
        longitude=HERE[1] if located else None,
    )


class _Result:
    def __init__(self, rows):
        self.rows = rows

    def scalars(self):
        return self

    def all(self):
        return self.rows


def _db(*results):
    db = AsyncMock()
    db.add = Mock()
    db.execute.side_effect = [_Result(rows) for rows in results]
    return db


@pytest.mark.parametrize(
    "latitude, longitude",
    [
        (None, None),
        ("", ""),
        ("abc", "90"),
        ("nan", "90"),
        ("95", "90"),
        ("23", "181"),
        ("0", "0"),
        ("23.7", None),
    ],
)
def test_bad_coordinates_are_ignored(latitude, longitude):
    assert sos_routing.parse_coordinates(latitude, longitude) is None


@pytest.mark.anyio
async def test_nearest_pharmacies_prefer_those_that_can_answer():
    near_phone_only = _pharmacy("phone only", 0.001)
    owner_far = _pharmacy("owner far", 0.05, owner=True)
    owner_near = _pharmacy("owner near", 0.01, owner=True)
    owner_away = _pharmacy("another city", 2.0, owner=True)
    second_phone_only = _pharmacy("phone only 2", 0.02)
    db = _db(
        [owner_far, owner_near, owner_away], [near_phone_only, second_phone_only]
    )

    chosen = await sos_routing.nearest_pharmacies(db, HERE)

    assert [pharmacy.name for pharmacy, _ in chosen] == [
        "phone only",
        "owner near",
        "owner far",
    ]
    distances = [distance for _, distance in chosen]
    assert distances == sorted(distances)
    assert distances[1] == pytest.approx(1.11, abs=0.02)
    for call in db.execute.await_args_list:
        sql = str(call.args[0].compile(dialect=postgresql.dialect()))
        assert "ORDER BY" in sql and "pharmacies.latitude IS NOT NULL" in sql


@pytest.mark.anyio
async def test_sos_notifies_owners_and_lists_the_rest():
    owner = _pharmacy("owner", 0.01, owner=True)
    phone_only = _pharmacy("phone only", 0.02)
    db = _db([owner], [phone_only], [])
    user = SimpleNamespace(id=uuid.uuid4())

    result = await demo.create_sos(
        demo.SosCreate(latitude=str(HERE[0]), longitude=str(HERE[1]), message="help"),
        user,
        db,
    )

    assert result["used_location"] is True
    assert result["notified_sample_pharmacies"] == 1
    assert [
        (item["status"], item["can_respond_in_app"]) for item in result["responses"]
    ] == [("notified", True), ("listed", False)]
    added = [call.args[0] for call in db.add.call_args_list]
    notices = [item for item in added if isinstance(item, DemoNotification)]
    assert [notice.user_id for notice in notices] == [owner.owner_id]


@pytest.mark.anyio
async def test_sos_still_works_without_a_location():
    db = _db([_pharmacy("any", owner=True)], [])
    result = await demo.create_sos(
        demo.SosCreate(latitude="broken", longitude=None),
        SimpleNamespace(id=uuid.uuid4()),
        db,
    )
    alert = db.add.call_args_list[0].args[0]
    assert isinstance(alert, SosAlert) and alert.latitude is None
    assert result["used_location"] is False
    assert result["responses"][0]["distance_km"] is None


@pytest.mark.anyio
async def test_sos_list_shows_who_was_told_and_how_far():
    alert = SosAlert(
        id=uuid.uuid4(),
        status="open",
        message="help",
        latitude=str(HERE[0]),
        longitude=str(HERE[1]),
    )
    near, far = _pharmacy("near", 0.01, owner=True), _pharmacy("far", 0.03)
    rows = [
        (SosResponse(id=uuid.uuid4(), alert_id=alert.id, status="listed"), far),
        (SosResponse(id=uuid.uuid4(), alert_id=alert.id, status="accepted"), near),
    ]
    db = _db([alert], rows)

    listed = (await demo.list_sos(SimpleNamespace(id=uuid.uuid4()), db))["alerts"][0]

    assert [item["pharmacy_name"] for item in listed["responses"]] == ["near", "far"]
    assert db.execute.await_count == 2


def test_the_exact_place_is_only_shown_after_accepting():
    alert = SosAlert(
        id=uuid.uuid4(),
        status="open",
        message="help",
        latitude=str(HERE[0]),
        longitude=str(HERE[1]),
        created_at=datetime.now(timezone.utc),
    )
    pharmacy = _pharmacy("owner", 0.01, owner=True)
    waiting = pharmacy_owner._owner_sos_payload(
        alert, SosResponse(status="notified"), pharmacy
    )
    accepted = pharmacy_owner._owner_sos_payload(
        alert, SosResponse(status="accepted"), pharmacy
    )
    assert waiting["distance_km"] == accepted["distance_km"] == pytest.approx(1.11, abs=0.02)
    assert waiting["latitude"] is None and waiting["longitude"] is None
    assert (accepted["latitude"], accepted["longitude"]) == HERE
