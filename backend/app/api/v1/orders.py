import json
import uuid
from decimal import ROUND_HALF_UP, Decimal
from typing import Literal

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, ConfigDict, Field, model_validator
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.dependencies import get_current_user
from app.core.pharmacy_metrics import increment_pharmacy_metric
from app.models.design_batch2 import MedicineOrder
from app.models.medicine import MedicineCatalog, PharmacyInventory
from app.models.payment import PaymentTransaction
from app.models.pharmacy import Pharmacy
from app.models.user import User

router = APIRouter(prefix="/orders", tags=["Orders"])


class OrderItemCreate(BaseModel):
    model_config = ConfigDict(extra="ignore")

    medicine_id: uuid.UUID | None = None
    name: str = Field(min_length=1, max_length=255)
    quantity: int = Field(ge=1, le=1000)
    unit_price: float | None = Field(default=None, ge=0)
    line_total: float | None = Field(default=None, ge=0)


class OrderCreate(BaseModel):
    items: list[OrderItemCreate] = Field(min_length=1, max_length=100)
    total: int = Field(ge=0, le=10_000_000)
    pharmacy_id: uuid.UUID | None = None
    delivery_method: Literal["delivery", "pickup"] = "pickup"
    payment_method: Literal["cod", "sslcommerz"] = "sslcommerz"
    contact_phone: str | None = Field(default=None, max_length=20)
    delivery_address: str | None = Field(default=None, max_length=500)
    latitude: float | None = Field(default=None, ge=-90, le=90)
    longitude: float | None = Field(default=None, ge=-180, le=180)

    @model_validator(mode="after")
    def validate_delivery_details(self):
        if (self.latitude is None) != (self.longitude is None):
            raise ValueError("Both latitude and longitude must be provided together")
        if (
            self.delivery_method == "delivery"
            and len((self.delivery_address or "").strip()) < 3
            and self.latitude is None
        ):
            raise ValueError(
                "A delivery address of at least 3 characters or live coordinates is required"
            )
        return self


async def _price_order(
    payload: OrderCreate,
    db: AsyncSession,
) -> tuple[list[dict], int]:
    """Price an order from the pharmacy's own stock list, not from the client."""
    quantities: dict[uuid.UUID, int] = {}
    for item in payload.items:
        if item.medicine_id is None:
            raise HTTPException(
                status_code=422,
                detail="Every ordered item needs a catalog medicine",
            )
        quantities[item.medicine_id] = (
            quantities.get(item.medicine_id, 0) + item.quantity
        )
    rows = (
        await db.execute(
            select(PharmacyInventory, MedicineCatalog)
            .join(
                MedicineCatalog,
                MedicineCatalog.id == PharmacyInventory.medicine_id,
            )
            .where(
                PharmacyInventory.pharmacy_id == payload.pharmacy_id,
                PharmacyInventory.medicine_id.in_(list(quantities)),
                MedicineCatalog.is_active.is_(True),
            )
        )
    ).all()
    stock = {medicine.id: (inventory, medicine) for inventory, medicine in rows}

    priced: list[dict] = []
    exact_total = Decimal("0")
    for medicine_id, quantity in quantities.items():
        inventory, medicine = stock.get(medicine_id, (None, None))
        if inventory is None or inventory.stock_status == "out_of_stock":
            raise HTTPException(
                status_code=409,
                detail=(
                    "একটি ওষুধ এই ফার্মেসিতে নেই / "
                    "A medicine is not in stock at this pharmacy"
                ),
            )
        # Owners may mark an item in stock without counting it (quantity 0).
        if inventory.quantity and quantity > inventory.quantity:
            raise HTTPException(
                status_code=409,
                detail=(
                    f"{medicine.brand_name}: মাত্র {inventory.quantity}টি আছে / "
                    f"only {inventory.quantity} left"
                ),
            )
        price = next(
            (
                Decimal(str(value))
                for value in (
                    inventory.price_per_unit,
                    inventory.price,
                    medicine.mrp,
                )
                if value is not None and value > 0
            ),
            None,
        )
        if price is None:
            raise HTTPException(
                status_code=409,
                detail=f"{medicine.brand_name}: price is not available",
            )
        line_total = price * quantity
        exact_total += line_total
        priced.append(
            {
                "medicine_id": str(medicine.id),
                "name": medicine.brand_name,
                "quantity": quantity,
                "unit_price": float(price),
                "line_total": float(line_total),
            }
        )
    total = max(
        1, int(exact_total.quantize(Decimal("1"), rounding=ROUND_HALF_UP))
    )
    # One taka covers rounding differences; anything more needs a new consent.
    if abs(total - payload.total) > 1:
        raise HTTPException(
            status_code=409,
            detail={
                "code": "price_changed",
                "message": (
                    f"এই ফার্মেসির বর্তমান মোট মূল্য ৳{total} / "
                    f"This pharmacy's current total is ৳{total}"
                ),
                "total": total,
            },
        )
    return priced, total


async def create_order_for_user(
    payload: OrderCreate,
    current_user: User,
    db: AsyncSession,
) -> dict:
    if payload.pharmacy_id is not None:
        pharmacy = await db.get(Pharmacy, payload.pharmacy_id)
        if pharmacy is None or not pharmacy.is_active:
            raise HTTPException(status_code=404, detail="Pharmacy not found")
        order_items, order_total = await _price_order(payload, db)
    else:
        order_items = [
            item.model_dump(mode="json", exclude_none=True)
            for item in payload.items
        ]
        order_total = payload.total

    order_id = uuid.uuid4()
    item = MedicineOrder(
        id=order_id,
        user_id=current_user.id,
        pharmacy_id=payload.pharmacy_id,
        items=json.dumps(order_items),
        total=order_total,
        status="placed",
        payment_status="unpaid",
        delivery_method=payload.delivery_method,
        delivery_address=payload.delivery_address,
        contact_phone=(
            payload.contact_phone or getattr(current_user, "phone_number", None)
        ),
        latitude=payload.latitude,
        longitude=payload.longitude,
        payment_method=payload.payment_method,
        demo_payment_notice=(
            (
                "Cash on delivery selected; payment is due when the order arrives."
                if payload.delivery_method == "delivery"
                else "Cash payment is due when the order is collected."
            )
            if payload.payment_method == "cod"
            else "Payment is pending; no charge has been made."
        ),
    )
    payment = PaymentTransaction(
        user_id=current_user.id,
        target_type="order",
        target_id=order_id,
        amount=Decimal(order_total),
        tran_id=f"HB{uuid.uuid4().hex[:30].upper()}",
        status="pending",
        mode=(
            "cash_on_delivery"
            if payload.payment_method == "cod"
            else "order_pending"
        ),
    )
    db.add(item)
    db.add(payment)
    if payload.pharmacy_id is not None:
        await increment_pharmacy_metric(db, payload.pharmacy_id, "orders")
    await db.commit()
    await db.refresh(item)
    return {
        "id": str(item.id),
        "pharmacy_id": str(item.pharmacy_id) if item.pharmacy_id else None,
        "items": json.loads(item.items),
        "status": item.status,
        "payment_status": item.payment_status,
        "payment_method": item.payment_method,
        "delivery_method": item.delivery_method,
        "delivery_address": item.delivery_address,
        "contact_phone": item.contact_phone,
        "latitude": float(item.latitude) if item.latitude is not None else None,
        "longitude": float(item.longitude) if item.longitude is not None else None,
        "total": item.total,
        "notice": item.demo_payment_notice,
        "created_at": (
            item.created_at.isoformat() if item.created_at else None
        ),
        "data_label": "নমুনা ডেটা · Sample data",
    }


async def list_orders_for_user(current_user: User, db: AsyncSession) -> dict:
    result = await db.execute(
        select(MedicineOrder)
        .where(MedicineOrder.user_id == current_user.id)
        .order_by(MedicineOrder.created_at.desc())
    )
    return {
        "data_label": "নমুনা ডেটা · Sample data",
        "orders": [
            {
                "id": str(order.id),
                "pharmacy_id": (
                    str(order.pharmacy_id)
                    if getattr(order, "pharmacy_id", None)
                    else None
                ),
                "items": json.loads(order.items),
                "total": order.total,
                "status": order.status,
                "payment_status": order.payment_status,
                "payment_method": getattr(order, "payment_method", "sslcommerz"),
                "delivery_method": getattr(order, "delivery_method", "pickup"),
                "delivery_address": getattr(order, "delivery_address", None),
                "contact_phone": getattr(order, "contact_phone", None),
                "latitude": (
                    float(order.latitude)
                    if getattr(order, "latitude", None) is not None
                    else None
                ),
                "longitude": (
                    float(order.longitude)
                    if getattr(order, "longitude", None) is not None
                    else None
                ),
                "notice": order.demo_payment_notice,
                "created_at": (
                    order.created_at.isoformat() if order.created_at else None
                ),
            }
            for order in result.scalars().all()
        ],
    }


@router.post("", status_code=201)
async def create_order(
    payload: OrderCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    return await create_order_for_user(payload, current_user, db)


@router.get("")
async def list_orders(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    return await list_orders_for_user(current_user, db)
