import json
import sys
import uuid
from datetime import datetime, timezone
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import AsyncMock, MagicMock

from fastapi import HTTPException
import pytest
from pydantic import ValidationError

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.api.v1.pharmacy_owner import (
    get_owner_profile,
    get_owner_inventory_item,
    get_owner_daily_analytics,
    update_owner_inventory_item,
    update_owner_order_status,
    update_owner_profile,
)
from app.api.v1.demo import OrderCreate, create_order
from app.models.design_batch2 import DemoNotification
from app.schemas.owner_features import (
    PharmacyOwnerInventoryUpdate,
    PharmacyOwnerOrderStatusUpdate,
    PharmacyOwnerProfileUpdate,
)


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

    def one_or_none(self):
        return self.value


@pytest.fixture
def anyio_backend():
    return "asyncio"


def _owner(pharmacy_id=None):
    return SimpleNamespace(
        id=uuid.uuid4(),
        role=SimpleNamespace(name="pharmacy"),
        pharmacy_id=pharmacy_id or uuid.uuid4(),
    )


def _pharmacy(pharmacy_id, owner_id):
    return SimpleNamespace(
        id=pharmacy_id,
        owner_id=owner_id,
        is_active=True,
        name="Sample pharmacy",
        address="Sample address",
        area="Sample area",
        city="Dhaka",
        phone=None,
        opening_hours=None,
        latitude=None,
        longitude=None,
        location=None,
    )


@pytest.mark.anyio
async def test_patient_cannot_read_or_update_pharmacy_profile():
    patient = SimpleNamespace(id=uuid.uuid4(), role=SimpleNamespace(name="patient"))
    db = AsyncMock()

    with pytest.raises(HTTPException) as read_error:
        await get_owner_profile(patient, db)
    with pytest.raises(HTTPException) as write_error:
        await update_owner_profile(PharmacyOwnerProfileUpdate(name="New name"), patient, db)

    assert read_error.value.status_code == 403
    assert write_error.value.status_code == 403
    db.execute.assert_not_awaited()


@pytest.mark.anyio
async def test_pharmacy_owner_profile_persists_location_coordinates():
    owner = _owner()
    pharmacy = _pharmacy(owner.pharmacy_id, owner.id)
    db = AsyncMock()
    db.execute.return_value = _Result(pharmacy)

    response = await update_owner_profile(
        PharmacyOwnerProfileUpdate(
            name="Updated pharmacy",
            opening_hours="09:00-21:00",
            latitude=23.75,
            longitude=90.39,
        ),
        owner,
        db,
    )

    assert pharmacy.name == "Updated pharmacy"
    assert pharmacy.opening_hours == "09:00-21:00"
    assert pharmacy.latitude == 23.75
    assert pharmacy.longitude == 90.39
    assert pharmacy.location is not None
    assert response["opening_hours"] == "09:00-21:00"
    assert response["latitude"] == 23.75
    assert response["longitude"] == 90.39
    db.commit.assert_awaited_once()


@pytest.mark.anyio
async def test_owner_inventory_lookup_is_scoped_to_assigned_pharmacy():
    owner = _owner()
    inventory = SimpleNamespace(
        id=uuid.uuid4(),
        pharmacy_id=owner.pharmacy_id,
        medicine_id=uuid.uuid4(),
        stock_status="in_stock",
        quantity=7,
        price_per_unit=12.5,
        price=12.5,
        last_updated=datetime.now(timezone.utc),
    )
    medicine = SimpleNamespace(
        id=inventory.medicine_id,
        brand_name="Sample medicine",
        generic_name="Sample generic",
        strength="10 mg",
        dosage_form="Tablet",
    )
    pharmacy = _pharmacy(owner.pharmacy_id, owner.id)
    db = AsyncMock()
    db.execute.side_effect = [_Result(pharmacy), _Result((inventory, medicine))]

    response = await get_owner_inventory_item(inventory.medicine_id, owner, db)

    assert response["medicine_id"] == str(inventory.medicine_id)
    assert response["quantity"] == 7
    assert response["price_per_unit"] == 12.5
    inventory_query = db.execute.await_args_list[1].args[0]
    assert owner.pharmacy_id in inventory_query.compile().params.values()


@pytest.mark.anyio
async def test_owner_inventory_put_uses_owner_pharmacy_and_stock_payload(monkeypatch):
    from app.api.v1 import pharmacy_owner

    owner = _owner()
    pharmacy = _pharmacy(owner.pharmacy_id, owner.id)
    db = AsyncMock()
    db.execute.return_value = _Result(pharmacy)
    update = AsyncMock(return_value={"success": True})
    monkeypatch.setattr(pharmacy_owner, "update_pharmacy_inventory", update)

    response = await update_owner_inventory_item(
        uuid.uuid4(),
        PharmacyOwnerInventoryUpdate(
            stock_status="low_stock",
            quantity=3,
            price_per_unit=15.5,
        ),
        owner,
        db,
    )

    assert response["success"] is True
    pharmacy_id, payload, _db, current_user = update.await_args.args
    assert pharmacy_id == owner.pharmacy_id
    assert payload.stock_status.value == "low_stock"
    assert payload.quantity == 3
    assert payload.price_per_unit == 15.5
    assert current_user is owner


@pytest.mark.anyio
async def test_order_placement_assigns_pharmacy_and_increments_daily_orders():
    from sqlalchemy.dialects import postgresql
    from app.models.design_batch2 import MedicineOrder

    user_id = uuid.uuid4()
    pharmacy_id = uuid.uuid4()
    db = AsyncMock()
    db.add = MagicMock()
    db.get.return_value = SimpleNamespace(is_active=True)

    tablet_id, syrup_id = uuid.uuid4(), uuid.uuid4()

    def stock_row(medicine_id, name, price):
        return (
            SimpleNamespace(
                stock_status="in_stock",
                quantity=20,
                price_per_unit=price,
                price=price,
            ),
            SimpleNamespace(id=medicine_id, brand_name=name, mrp=None),
        )

    db.execute.side_effect = [
        SimpleNamespace(
            all=lambda: [
                stock_row(tablet_id, "Sample medicine", 7),
                stock_row(syrup_id, "Sample syrup", 15),
            ]
        ),
        None,
    ]
    response = await create_order(
        OrderCreate(
            items=[
                {"medicine_id": tablet_id, "name": "Sample medicine", "quantity": 1},
                {"medicine_id": syrup_id, "name": "Sample syrup", "quantity": 2},
            ],
            total=37,
            pharmacy_id=pharmacy_id,
            delivery_method="pickup",
            payment_method="cod",
        ),
        SimpleNamespace(id=user_id),
        db,
    )

    order = db.add.call_args_list[0].args[0]
    assert isinstance(order, MedicineOrder)
    assert order.user_id == user_id
    assert order.pharmacy_id == pharmacy_id
    assert len(json.loads(order.items)) == 2
    assert order.delivery_method == "pickup"
    assert order.payment_method == "cod"
    assert response["pharmacy_id"] == str(pharmacy_id)
    assert response["payment_status"] == "unpaid"
    assert response["notice"] == "Cash payment is due when the order is collected."
    metric_insert = db.execute.await_args.args[0]
    compiled = metric_insert.compile(dialect=postgresql.dialect())
    assert compiled.params["orders"] == 1
    db.commit.assert_awaited_once()


@pytest.mark.anyio
async def test_daily_analytics_are_owner_scoped_and_include_order_count():
    owner = _owner()
    pharmacy = _pharmacy(owner.pharmacy_id, owner.id)
    metric = SimpleNamespace(views=8, searches=5, orders=2, day=datetime.now(timezone.utc).date())
    db = AsyncMock()
    db.execute.side_effect = [_Result(pharmacy), _Result(metric)]

    response = await get_owner_daily_analytics(None, owner, db)

    assert response["views"] == 8
    assert response["searches"] == 5
    assert response["orders"] == 2
    metric_query = db.execute.await_args_list[1].args[0]
    assert owner.pharmacy_id in metric_query.compile().params.values()


@pytest.mark.anyio
async def test_order_status_lifecycle_notifies_patient_and_rejects_invalid_transition():
    owner = _owner()
    order = SimpleNamespace(
        id=uuid.uuid4(),
        user_id=uuid.uuid4(),
        pharmacy_id=owner.pharmacy_id,
        status="placed",
        payment_status="paid",
    )
    pharmacy = _pharmacy(owner.pharmacy_id, owner.id)

    for next_status, previous_status in (
        ("accepted", "placed"),
        ("ready", "accepted"),
        ("delivered", "ready"),
    ):
        order.status = previous_status
        db = AsyncMock()
        db.add = MagicMock()
        db.execute.side_effect = [_Result(pharmacy), _Result(order)]

        response = await update_owner_order_status(
            order.id,
            PharmacyOwnerOrderStatusUpdate(status=next_status),
            owner,
            db,
        )

        notification = db.add.call_args.args[0]
        assert response["status"] == next_status
        assert isinstance(notification, DemoNotification)
        assert notification.user_id == order.user_id
        assert notification.category == "order"
        db.commit.assert_awaited_once()

    db = AsyncMock()
    db.add = MagicMock()
    db.execute.side_effect = [_Result(pharmacy), _Result(order)]
    with pytest.raises(HTTPException) as error:
        await update_owner_order_status(
            order.id,
            PharmacyOwnerOrderStatusUpdate(status="ready"),
            owner,
            db,
        )
    assert error.value.status_code == 409


@pytest.mark.anyio
async def test_cash_on_delivery_order_can_be_accepted_without_pretending_paid():
    owner = _owner()
    order = SimpleNamespace(
        id=uuid.uuid4(),
        user_id=uuid.uuid4(),
        pharmacy_id=owner.pharmacy_id,
        status="placed",
        payment_status="unpaid",
        payment_method="cod",
    )
    pharmacy = _pharmacy(owner.pharmacy_id, owner.id)
    db = AsyncMock()
    db.add = MagicMock()
    db.execute.side_effect = [_Result(pharmacy), _Result(order)]

    response = await update_owner_order_status(
        order.id,
        PharmacyOwnerOrderStatusUpdate(status="accepted"),
        owner,
        db,
    )

    assert response["status"] == "accepted"
    assert order.payment_status == "unpaid"
    db.commit.assert_awaited_once()


def test_home_delivery_requires_a_delivery_address():
    with pytest.raises(ValidationError):
        OrderCreate(
            items=[{"name": "Sample medicine", "quantity": 1}],
            total=12,
            delivery_method="delivery",
        )


@pytest.mark.anyio
async def test_pharmacy_owner_cannot_accept_unpaid_order():
    owner = _owner()
    order = SimpleNamespace(
        id=uuid.uuid4(),
        user_id=uuid.uuid4(),
        pharmacy_id=owner.pharmacy_id,
        status="placed",
        payment_status="unpaid",
    )
    pharmacy = _pharmacy(owner.pharmacy_id, owner.id)
    db = AsyncMock()
    db.execute.side_effect = [_Result(pharmacy), _Result(order)]

    with pytest.raises(HTTPException) as error:
        await update_owner_order_status(
            order.id,
            PharmacyOwnerOrderStatusUpdate(status="accepted"),
            owner,
            db,
        )

    assert error.value.status_code == 409
    assert "payment is confirmed" in error.value.detail
    db.commit.assert_not_awaited()


@pytest.mark.anyio
async def test_owner_can_reject_order_and_notifies_patient():
    owner = _owner()
    order = SimpleNamespace(
        id=uuid.uuid4(),
        user_id=uuid.uuid4(),
        pharmacy_id=owner.pharmacy_id,
        status="placed",
    )
    pharmacy = _pharmacy(owner.pharmacy_id, owner.id)
    db = AsyncMock()
    db.add = MagicMock()
    db.execute.side_effect = [_Result(pharmacy), _Result(order)]

    response = await update_owner_order_status(
        order.id,
        PharmacyOwnerOrderStatusUpdate(status="rejected", reason="Out of stock"),
        owner,
        db,
    )

    notification = db.add.call_args.args[0]
    assert response["status"] == "rejected"
    assert "Out of stock" in notification.message
    assert notification.user_id == order.user_id
    db.commit.assert_awaited_once()


@pytest.mark.anyio
async def test_owner_cannot_see_order_assigned_to_another_pharmacy():
    owner = _owner()
    pharmacy = _pharmacy(owner.pharmacy_id, owner.id)
    order_id = uuid.uuid4()
    db = AsyncMock()
    db.execute.side_effect = [_Result(pharmacy), _Result(None)]

    with pytest.raises(HTTPException) as error:
        await update_owner_order_status(
            order_id,
            PharmacyOwnerOrderStatusUpdate(status="accepted"),
            owner,
            db,
        )

    assert error.value.status_code == 404
    order_query = db.execute.await_args_list[1].args[0]
    assert owner.pharmacy_id in order_query.compile().params.values()
    db.commit.assert_not_awaited()
