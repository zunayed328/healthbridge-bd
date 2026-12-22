"""Saving stock writes a history row; its time must fit the column."""

import uuid
from types import SimpleNamespace
from unittest.mock import AsyncMock, MagicMock

import pytest

from app.api.v1.inventory import update_pharmacy_inventory
from app.models.inventory_event import InventoryEvent
from app.models.medicine import PharmacyInventory
from app.schemas.inventory import InventoryUpdateRequest, StockStatus


@pytest.mark.anyio
async def test_saving_stock_writes_times_the_database_accepts():
    owner = SimpleNamespace(
        id=uuid.uuid4(), role=SimpleNamespace(name="pharmacy_owner")
    )
    pharmacy = SimpleNamespace(id=uuid.uuid4(), owner_id=owner.id)
    medicine = SimpleNamespace(id=uuid.uuid4(), brand_name="Napa")
    stock = SimpleNamespace(
        id=uuid.uuid4(), medicine_id=medicine.id, quantity=16, stock_status="in_stock"
    )
    db = AsyncMock()
    db.add = MagicMock()
    db.execute.side_effect = [
        MagicMock(scalar_one_or_none=MagicMock(return_value=row))
        for row in (pharmacy, medicine, stock)
    ]

    await update_pharmacy_inventory(
        pharmacy.id,
        InventoryUpdateRequest(
            medicine_id=medicine.id,
            stock_status=StockStatus.IN_STOCK,
            quantity=21,
            price_per_unit=460,
        ),
        db,
        owner,
    )

    event = db.add.call_args.args[0]
    # asyncpg refuses a time zone in one column and needs it in the other.
    assert InventoryEvent.__table__.c.created_at.type.timezone is False
    assert event.created_at.tzinfo is None
    assert PharmacyInventory.__table__.c.last_updated.type.timezone is True
    assert stock.last_updated.tzinfo is not None
    assert (event.quantity_before, event.quantity_after) == (16, 21)
