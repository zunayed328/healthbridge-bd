import sys
import uuid
from decimal import Decimal
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import AsyncMock, Mock

import httpx
import pytest
from sqlalchemy.dialects import postgresql
from sqlalchemy.exc import SQLAlchemyError

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.api.v1.auth import update_me as update_auth_me
from app.api.v1.medicines import search_medicines
from app.api.v1.orders import OrderCreate, create_order
from app.api.v1.payments import init_sslcommerz_payment
from app.api.v1 import pharmacies as pharmacy_api
from app.models.design_batch2 import MedicineOrder
from app.models.payment import PaymentTransaction
from app.schemas.user import UserProfileUpdate
from app.schemas.payments import PaymentInitRequest


class _Result:
    def __init__(self, value=None, values=None, rows=None):
        self.value = value
        self.values = values or []
        self.rows = rows or []

    def scalar(self):
        return self.value

    def scalars(self):
        return SimpleNamespace(all=lambda: self.values)

    def mappings(self):
        return SimpleNamespace(all=lambda: self.rows)


@pytest.mark.anyio
async def test_medicine_search_orders_exact_brand_before_prefix_and_generic():
    db = AsyncMock()
    db.execute.side_effect = [
        _Result(value=2),
        _Result(values=[]),
    ]

    await search_medicines("Napa", 20, 0, db)

    statement = db.execute.await_args_list[1].args[0]
    compiled = str(statement.compile(dialect=postgresql.dialect()))
    assert "CASE WHEN (lower(medicine_catalog.brand_name) = lower(" in compiled
    assert "lower(medicine_catalog.brand_name) LIKE (lower(" in compiled
    assert compiled.index("ORDER BY") < compiled.index("CASE WHEN")


def test_order_accepts_short_address_or_coordinates_and_requires_coordinate_pair():
    assert OrderCreate(
        items=[{"name": "Sample tablet", "quantity": 1}],
        total=10,
        delivery_method="delivery",
        delivery_address="Mirpur",
    ).delivery_address == "Mirpur"
    assert OrderCreate(
        items=[{"name": "Sample tablet", "quantity": 1}],
        total=10,
        delivery_method="delivery",
        latitude=23.8,
        longitude=90.4,
    ).latitude == 23.8
    with pytest.raises(ValueError):
        OrderCreate(
            items=[{"name": "Sample tablet", "quantity": 1}],
            total=10,
            delivery_method="delivery",
            delivery_address="",
        )
    with pytest.raises(ValueError):
        OrderCreate(
            items=[{"name": "Sample tablet", "quantity": 1}],
            total=10,
            delivery_method="delivery",
            latitude=23.8,
        )


@pytest.mark.anyio
async def test_order_persists_contact_location_and_payment_history_transaction():
    user = SimpleNamespace(id=uuid.uuid4(), phone_number="+8801712345678")
    db = AsyncMock()
    db.add = Mock()

    response = await create_order(
        OrderCreate(
            items=[{"name": "Sample tablet", "quantity": 2}],
            total=50,
            delivery_method="delivery",
            payment_method="cod",
            contact_phone="+8801812345678",
            delivery_address="Mirpur",
            latitude=23.8,
            longitude=90.4,
        ),
        user,
        db,
    )

    order, payment = [call.args[0] for call in db.add.call_args_list]
    assert isinstance(order, MedicineOrder)
    assert isinstance(payment, PaymentTransaction)
    assert response["contact_phone"] == "+8801812345678"
    assert response["latitude"] == 23.8
    assert order.delivery_address == "Mirpur"
    assert payment.target_id == order.id
    assert payment.target_type == "order"
    assert payment.amount == Decimal("50")
    assert payment.mode == "cash_on_delivery"
    db.commit.assert_awaited_once()


@pytest.mark.anyio
async def test_sslcommerz_initialization_reuses_order_history_transaction(
    monkeypatch,
):
    from app.api.v1 import payments

    monkeypatch.setattr(payments.settings, "SSLCOMMERZ_STORE_ID", "")
    monkeypatch.setattr(payments.settings, "SSLCOMMERZ_STORE_PASSWD", "")
    order_id = uuid.uuid4()
    user_id = uuid.uuid4()
    order = SimpleNamespace(
        id=order_id,
        user_id=user_id,
        payment_status="unpaid",
        payment_method="sslcommerz",
        total=50,
    )
    payment = SimpleNamespace(
        id=uuid.uuid4(),
        user_id=user_id,
        target_type="order",
        target_id=order_id,
        amount=Decimal("50"),
        currency="BDT",
        tran_id="HB-SAMPLE-TRANSACTION",
        status="pending",
        mode="order_pending",
    )
    db = AsyncMock()
    db.scalar.side_effect = [order, payment]
    db.add = Mock()

    response = await init_sslcommerz_payment(
        PaymentInitRequest(target_type="order", target_id=order_id),
        SimpleNamespace(id=user_id, phone_number=None),
        db,
    )

    assert response["payment_id"] == str(payment.id)
    assert payment.mode == "sandbox_simulation"
    assert order.payment_status == "initiated"
    db.add.assert_not_called()
    db.commit.assert_awaited_once()


@pytest.mark.anyio
async def test_auth_profile_patch_updates_supported_fields_without_losing_nulls():
    user = SimpleNamespace(
        id=uuid.uuid4(),
        full_name="Sample Patient",
        phone_number="+8801712345678",
        blood_group=None,
        allergies=None,
        emergency_contact=None,
        avatar_url=None,
    )
    db = AsyncMock()

    response = await update_auth_me(
        UserProfileUpdate(
            blood_group="A+",
            allergies="Pollen",
            emergency_contact="01712345678",
            phone_number="01812345678",
            avatar_url="/uploads/avatars/sample.jpg",
        ),
        user,
        db,
    )

    assert response is user
    assert user.blood_group == "A+"
    assert user.allergies == "Pollen"
    assert user.emergency_contact == "01712345678"
    assert user.phone_number == "+8801812345678"
    assert user.avatar_url == "/uploads/avatars/sample.jpg"
    db.commit.assert_awaited_once()


@pytest.mark.anyio
async def test_nearby_returns_labeled_sample_data_after_geospatial_and_osm_failures(
    monkeypatch,
):
    monkeypatch.setattr(
        pharmacy_api,
        "_seed_dhaka_pharmacies_if_empty",
        AsyncMock(),
    )
    monkeypatch.setattr(
        pharmacy_api,
        "_database_fallback_pharmacies",
        AsyncMock(return_value=[]),
    )
    monkeypatch.setattr(
        pharmacy_api,
        "_fetch_osm_pharmacies",
        AsyncMock(side_effect=httpx.ConnectError("unavailable")),
    )
    db = AsyncMock()
    db.execute.side_effect = SQLAlchemyError("PostGIS unavailable")

    response = await pharmacy_api.find_nearby_pharmacies(
        23.8,
        90.4,
        5,
        db,
    )

    assert response.total == 4
    assert {item.area for item in response.pharmacies} == {
        "Mirpur",
        "Dhanmondi",
        "Uttara",
        "Gulshan",
    }
    assert all(item.source == "sample" for item in response.pharmacies)
    assert db.rollback.await_count == 1


@pytest.mark.anyio
async def test_empty_pharmacy_table_seeds_four_sample_dhaka_areas():
    db = AsyncMock()
    db.scalar.return_value = 0
    db.add_all = Mock()

    await pharmacy_api._seed_dhaka_pharmacies_if_empty(db)

    seeded = db.add_all.call_args.args[0]
    assert len(seeded) == 4
    assert {item.area for item in seeded} == {
        "Mirpur",
        "Dhanmondi",
        "Uttara",
        "Gulshan",
    }
    assert all(item.name.startswith("Sample pharmacy - ") for item in seeded)
    db.commit.assert_awaited_once()
