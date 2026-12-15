import json
import uuid
from decimal import Decimal
from typing import Literal

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field, model_validator
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.dependencies import get_current_user
from app.core.pharmacy_metrics import increment_pharmacy_metric
from app.models.design_batch2 import MedicineOrder
from app.models.payment import PaymentTransaction
from app.models.pharmacy import Pharmacy
from app.models.user import User

router = APIRouter(prefix="/orders", tags=["Orders"])


class OrderCreate(BaseModel):
    items: list[dict] = Field(min_length=1)
    total: int = Field(ge=0)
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


async def create_order_for_user(
    payload: OrderCreate,
    current_user: User,
    db: AsyncSession,
) -> dict:
    if payload.pharmacy_id is not None:
        pharmacy = await db.get(Pharmacy, payload.pharmacy_id)
        if pharmacy is None or not pharmacy.is_active:
            raise HTTPException(status_code=404, detail="Pharmacy not found")

    order_id = uuid.uuid4()
    item = MedicineOrder(
        id=order_id,
        user_id=current_user.id,
        pharmacy_id=payload.pharmacy_id,
        items=json.dumps(payload.items),
        total=payload.total,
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
        amount=Decimal(payload.total),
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
