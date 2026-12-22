"""What User A asks for is visible to, and can be answered by, other people."""

import uuid
from datetime import datetime, timedelta, timezone
from types import SimpleNamespace
from unittest.mock import AsyncMock, Mock

import pytest
from fastapi import HTTPException
from sqlalchemy.dialects import postgresql

from app.api.v1 import admin, community, demo, pharmacy_owner
from app.models.audit import AuditEvent
from app.models.design_batch2 import (
    BloodRequest,
    DemoNotification,
    SosAlert,
    SosResponse,
)
from app.schemas.owner_features import PharmacyOwnerBloodAccept
from app.services.blood_community import normal_group

HERE = (23.7985, 90.3537)


@pytest.fixture
def anyio_backend():
    return "asyncio"


class _Rows:
    def __init__(self, rows):
        self.rows = rows

    def scalars(self):
        return self

    def unique(self):
        return self

    def all(self):
        return self.rows


def _user(role="patient", name="User", phone="01700000000"):
    return SimpleNamespace(
        id=uuid.uuid4(),
        full_name=name,
        phone_number=phone,
        role=SimpleNamespace(name=role),
        blood_group=None,
        is_active=True,
    )


def _db(*results, item=None, scalar=None):
    db = AsyncMock()
    db.add = Mock()
    db.execute.side_effect = [_Rows(rows) for rows in results]
    db.get.return_value = item
    db.scalar.return_value = scalar
    return db


def _alert(requester, north=0.01, **changes):
    values = {
        "id": uuid.uuid4(),
        "user_id": requester.id,
        "latitude": str(HERE[0] + north),
        "longitude": str(HERE[1]),
        "message": "help",
        "status": "open",
        "requester_name": requester.full_name,
        "requester_phone": requester.phone_number,
        "created_at": datetime.now(timezone.utc),
    }
    return SosAlert(**{**values, **changes})


def _added(db, kind):
    return [
        call.args[0] for call in db.add.call_args_list if isinstance(call.args[0], kind)
    ]


def _sql(call):
    return str(call.args[0].compile(dialect=postgresql.dialect()))


@pytest.mark.anyio
async def test_sos_saves_who_asked_and_where():
    requester = _user(name="User A", phone="01711111111")
    db = _db([], [], [])

    await demo.create_sos(
        demo.SosCreate(latitude=str(HERE[0]), longitude=str(HERE[1]), message="help"),
        requester,
        db,
    )

    alert = _added(db, SosAlert)[0]
    assert (alert.requester_name, alert.requester_phone) == ("User A", "01711111111")
    assert (alert.latitude, alert.status) == (str(HERE[0]), "open")


@pytest.mark.anyio
async def test_nearby_user_sees_and_answers_an_sos():
    user_a, user_b = _user(name="User A", phone="01711111111"), _user(name="User B")
    alert, far = _alert(user_a), _alert(user_a, north=2)
    db = _db([], [alert, far])

    result = await community.list_community_sos(*HERE, user_b, db)

    assert [item["id"] for item in result["alerts"]] == [str(alert.id)]
    seen = result["alerts"][0]
    assert seen["requester_name"] == "User A" and seen["can_respond"]
    assert seen["distance_km"] == pytest.approx(1.11, abs=0.02)
    # Nobody gets a stranger's phone number or address just by looking.
    assert seen["requester_phone"] is seen["latitude"] is seen["longitude"] is None
    assert "sos_alerts.user_id !=" in _sql(db.execute.await_args_list[1])

    db = _db(item=alert)
    answered = await community.respond_to_sos(alert.id, user_b, db)

    assert answered["status"] == "responding"
    assert answered["requester_phone"] == "01711111111"
    assert answered["latitude"] == pytest.approx(HERE[0] + 0.01)
    assert (alert.responder_name, alert.responder_role) == ("User B", "patient")
    assert [notice.user_id for notice in _added(db, DemoNotification)] == [user_a.id]


@pytest.mark.anyio
async def test_requester_sees_who_answers_and_can_close_the_sos():
    user_a, doctor = _user(), _user("doctor", "Doctor B", "01722222222")
    alert = _alert(user_a)
    await community.respond_to_sos(alert.id, doctor, _db(item=alert))

    mine = await demo.list_sos(user_a, _db([alert], []))

    responder = mine["alerts"][0]["responder"]
    assert responder["name"] == "Doctor B" and responder["role"] == "doctor"
    assert responder["phone"] == "01722222222"

    db = _db(item=alert)
    with pytest.raises(HTTPException) as error:
        await community.resolve_own_sos(alert.id, doctor, db)
    assert error.value.status_code == 404
    done = await community.resolve_own_sos(alert.id, user_a, db)
    assert done["status"] == "resolved" and alert.resolved_at is not None
    assert [notice.user_id for notice in _added(db, DemoNotification)] == [doctor.id]


@pytest.mark.anyio
@pytest.mark.parametrize(
    "changes, own, code",
    [
        ({}, True, 409),
        ({"status": "responding"}, False, 409),
        ({"status": "resolved"}, False, 404),
        ({"created_at": datetime(2026, 1, 1, tzinfo=timezone.utc)}, False, 404),
    ],
)
async def test_sos_that_cannot_be_answered(changes, own, code):
    requester = _user()
    alert = _alert(requester, **changes)
    db = _db(item=alert)

    with pytest.raises(HTTPException) as error:
        await community.respond_to_sos(alert.id, requester if own else _user(), db)

    assert error.value.status_code == code
    db.commit.assert_not_awaited()


@pytest.mark.anyio
async def test_pharmacy_can_call_at_once_and_accept(monkeypatch):
    user_a, owner = _user(name="User A", phone="01711111111"), _user("pharmacy_owner")
    alert = _alert(user_a)
    pharmacy = SimpleNamespace(
        id=uuid.uuid4(), name="Pharmacy C", phone="01733333333", owner_id=owner.id,
        latitude=HERE[0], longitude=HERE[1],
    )
    response = SosResponse(
        id=uuid.uuid4(), alert_id=alert.id, pharmacy_id=pharmacy.id, status="notified"
    )
    before = pharmacy_owner._owner_sos_payload(alert, response, pharmacy)
    assert before["requester_phone"] == "01711111111"
    assert before["latitude"] is None

    monkeypatch.setattr(
        pharmacy_owner, "_owned_pharmacy", AsyncMock(return_value=pharmacy)
    )
    db = _db(item=alert, scalar=response)
    db.execute.side_effect = None
    db.execute.return_value = Mock(scalar_one_or_none=Mock(return_value=response))
    await pharmacy_owner.accept_owner_sos(alert.id, owner, db)

    assert (alert.status, alert.responder_name) == ("responding", "Pharmacy C")
    assert alert.responder_role == "pharmacy_owner"


@pytest.mark.anyio
async def test_admin_sees_every_sos_and_resolves_it():
    user_a, boss = _user(name="User A", phone="01711111111"), _user("admin")
    alert = _alert(user_a, north=2)

    result = await admin.list_all_sos(100, _db([(alert, user_a)]))

    assert result["active"] == 1
    assert result["alerts"][0]["requester_phone"] == "01711111111"
    assert result["alerts"][0]["latitude"] == pytest.approx(HERE[0] + 2)

    db = _db(item=alert)
    assert (await admin.resolve_sos(alert.id, db, boss))["status"] == "resolved"
    assert _added(db, AuditEvent)[0].action == "resolve_sos"
    assert _added(db, DemoNotification)[0].user_id == user_a.id


def _blood(requester, **changes):
    values = {
        "id": uuid.uuid4(),
        "user_id": requester.id,
        "blood_group": "O+",
        "location": "Mirpur",
        "urgency": "Urgent",
        "status": "open",
        "requester_name": requester.full_name,
        "requester_phone": requester.phone_number,
        "hospital": "Hospital",
        "units_needed": 1,
        "created_at": datetime.now(timezone.utc),
    }
    return BloodRequest(**{**values, **changes})


@pytest.mark.anyio
@pytest.mark.parametrize("role", ["patient", "doctor", "pharmacy_owner", "admin"])
async def test_every_role_sees_and_answers_a_blood_request(role):
    user_a = _user(name="User A", phone="01711111111")
    user_b = _user(role, "User B", "01722222222")
    item = _blood(user_a)

    feed = await demo.list_blood(user_b, _db([item], scalar="o +"))

    seen = feed["requests"][0]
    assert seen["can_accept"] and seen["matches_my_group"]
    assert not seen["is_requester"] and "requester_phone" not in seen

    db = _db(item=item)
    answered = await demo.accept_blood_request(
        str(item.id), demo.BloodAccept(), user_b, db
    )
    assert answered["status"] == "accepted"
    assert answered["requester_phone"] == "01711111111"
    assert _added(db, DemoNotification)[0].user_id == user_a.id

    mine = (await demo.list_blood(user_a, _db([item])))["requests"][0]
    assert mine["is_requester"] and not mine["matches_my_group"]
    assert mine["donor_phone"] == "01722222222"
    done = await demo.fulfill_blood_request(str(item.id), user_a, _db(item=item))
    assert done["status"] == "fulfilled"


@pytest.mark.anyio
async def test_pharmacy_and_admin_blood_views(monkeypatch):
    user_a, owner = _user(name="User A"), _user("pharmacy_owner")
    item = _blood(user_a)
    monkeypatch.setattr(pharmacy_owner, "_owned_pharmacy", AsyncMock())
    db = _db(item=item)

    await pharmacy_owner.accept_owner_blood(
        item.id,
        PharmacyOwnerBloodAccept(donor_name="Donor", donor_phone="01744444444"),
        owner,
        db,
    )
    listed = await admin.list_all_blood_requests(100, _db([item]))

    assert _added(db, DemoNotification)[0].user_id == user_a.id
    assert listed["requests"][0]["status"] == "accepted"
    assert listed["requests"][0]["donor_phone"] == "01744444444"


@pytest.mark.parametrize(
    "text, group",
    [("o +", "O+"), ("AB-", "AB-"), ("unknown", None), ("", None), (None, None)],
)
def test_blood_group_text(text, group):
    assert normal_group(text) == group


def _account(role="patient", **changes):
    values = dict(
        id=uuid.uuid4(),
        full_name="User A",
        email="a@example.com",
        phone_number="01711111111",
        password_hash="secret-hash",
        blood_group="O+",
        role=SimpleNamespace(name=role),
        is_active=True,
        created_at=datetime.now(timezone.utc) - timedelta(days=3),
        last_login_at=None,
    )
    return SimpleNamespace(**{**values, **changes})


@pytest.mark.anyio
async def test_user_directory_shows_account_facts_only():
    db = _db([_account(), _account("pharmacy")], scalar=2)

    result = await admin.list_accounts("pharmacy", "50%", 50, 0, db)

    assert result["total"] == 2
    assert set(result["users"][0]) == {
        "id", "name", "email", "role", "is_active", "joined_at", "last_login_at",
        "can_change_status",
    }
    assert result["users"][1]["role"] == "pharmacy_owner"
    sql = _sql(db.execute.await_args)
    assert "users.email NOT LIKE" in sql and "roles.name IN" in sql


@pytest.mark.anyio
async def test_admin_suspends_and_restores_an_account():
    boss, account = _account("admin"), _account("doctor")
    listing = SimpleNamespace(is_listed=True)
    db = AsyncMock()
    db.add = Mock()
    db.scalar.side_effect = [account, SimpleNamespace(id=uuid.uuid4()), listing]

    result = await admin.change_account_status(
        account.id, admin.AccountStatusUpdate(is_active=False), db, boss
    )

    assert result["is_active"] is account.is_active is listing.is_listed is False
    assert "UPDATE pharmacies" in _sql(db.execute.await_args)
    assert _added(db, AuditEvent)[0].action == "suspend_account"


@pytest.mark.anyio
@pytest.mark.parametrize(
    "account, code",
    [
        (_account("admin"), 409),
        (_account(email="deleted-1@deleted.invalid", is_active=False), 404),
        (None, 404),
    ],
)
async def test_accounts_that_cannot_be_changed(account, code):
    db = _db(scalar=account)
    with pytest.raises(HTTPException) as error:
        await admin.change_account_status(
            uuid.uuid4(), admin.AccountStatusUpdate(is_active=True), db, _account("admin")
        )
    assert error.value.status_code == code
    db.commit.assert_not_awaited()
