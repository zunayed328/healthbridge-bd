import uuid
import json
from datetime import date, datetime, timedelta, timezone

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import and_, func, or_, select, update
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.dependencies import get_current_user
from app.core.pharmacy_metrics import increment_pharmacy_metric
from app.api.v1.inventory import update_pharmacy_inventory
from app.models.design_batch2 import (
    BloodRequest,
    DemoNotification,
    MedicineOrder,
    SosAlert,
    SosResponse,
)
from app.models.inventory_event import InventoryEvent
from app.models.medicine import MedicineCatalog, PharmacyInventory
from app.models.owner_features import MockWhatsAppCommand, PharmacyDailyMetric
from app.models.payment import PaymentTransaction
from app.models.pharmacy import Pharmacy
from app.models.user import User
from app.schemas.inventory import (
    InventoryUpdateRequest,
    InventoryUpdateResponse,
    StockStatus,
)
from app.services.blood_community import notify_donor_found
from app.services.sos_community import set_responder
from app.services.sos_routing import parse_coordinates, pharmacy_distance_km
from app.schemas.owner_features import (
    PharmacyOwnerBloodAccept,
    PharmacyOwnerCatalogResponse,
    PharmacyOwnerDailyAnalytics,
    PharmacyOwnerDashboard,
    PharmacyOwnerInventoryItem,
    PharmacyOwnerInventoryList,
    PharmacyOwnerInventoryUpdate,
    PharmacyOwnerOrderStatusUpdate,
    PharmacyOwnerOrdersResponse,
    PharmacyOwnerProfile,
    PharmacyOwnerProfileUpdate,
)

def _owner_sos_payload(
    alert: SosAlert, response: SosResponse, pharmacy: Pharmacy
) -> dict:
    position = parse_coordinates(alert.latitude, alert.longitude)
    accepted = response.status == "accepted"
    return {
        "id": str(alert.id),
        "message": alert.message,
        "status": alert.status,
        "created_at": alert.created_at.isoformat(),
        "distance_km": pharmacy_distance_km(position, pharmacy),
        # This pharmacy was asked for help, so it may call right away.
        "requester_name": alert.requester_name,
        "requester_phone": alert.requester_phone,
        "responder_name": alert.responder_name,
        # The exact place is only for the pharmacy that agreed to help.
        "latitude": position[0] if position and accepted else None,
        "longitude": position[1] if position and accepted else None,
    }


router = APIRouter(prefix="/pharmacy-owner", tags=["Pharmacy owner"])


_MIRPUR_1_LATITUDE = 23.7985
_MIRPUR_1_LONGITUDE = 90.3537

_PRIORITY_BRANDS = (
    "Napa",
    "Ace",
    "Seclo",
    "Sergel",
    "Monas",
    "Maxpro",
    "Fexo",
    "Napa Extra",
    "Orsaline-N",
    "Azithrocin",
    "Cef-3",
    "Losectil",
    "Alatrol",
    "Comet",
    "Amdocal",
    "Renova",
    "Zimax",
    "Fast",
)


async def ensure_pharmacy_seeded_inventory(
    db: AsyncSession,
    pharmacy: Pharmacy,
    fallback_user_id: uuid.UUID,
) -> int:
    """Seed up to 500 catalog medicines, 4 sample orders, and daily metrics if empty."""
    changed = False
    seeded_count = 0

    inv_count = await db.scalar(
        select(func.count(PharmacyInventory.id)).where(
            PharmacyInventory.pharmacy_id == pharmacy.id
        )
    )
    selected_medicines: list[MedicineCatalog] = []
    if not inv_count:
        priority_rows = (
            await db.execute(
                select(MedicineCatalog)
                .where(
                    MedicineCatalog.is_active.is_(True),
                    MedicineCatalog.brand_name.in_(_PRIORITY_BRANDS),
                )
                .order_by(
                    MedicineCatalog.brand_name.asc(),
                    MedicineCatalog.mrp.asc().nulls_last(),
                )
            )
        ).scalars().all()

        seen_ids: set[uuid.UUID] = set()
        for med in priority_rows:
            if med.id not in seen_ids:
                seen_ids.add(med.id)
                selected_medicines.append(med)
                if len(selected_medicines) >= 500:
                    break

        if len(selected_medicines) < 500:
            remaining_rows = (
                await db.execute(
                    select(MedicineCatalog)
                    .where(MedicineCatalog.is_active.is_(True))
                    .order_by(
                        MedicineCatalog.brand_name.asc(),
                        MedicineCatalog.id.asc(),
                    )
                    .limit(600)
                )
            ).scalars().all()
            for med in remaining_rows:
                if med.id not in seen_ids:
                    seen_ids.add(med.id)
                    selected_medicines.append(med)
                    if len(selected_medicines) >= 500:
                        break

        inventory_rows: list[PharmacyInventory] = []
        for idx, medicine in enumerate(selected_medicines):
            if 15 <= idx < 30:
                qty = 15 + (idx % 5)  # 15 low-stock items (15..19 < 20)
                status_val = StockStatus.LOW_STOCK.value
            else:
                qty = 20 + ((idx * 37 + 25) % 431)  # 20..450 units
                status_val = StockStatus.IN_STOCK.value

            raw_mrp = getattr(medicine, "mrp", None)
            unit_price = (
                float(raw_mrp)
                if raw_mrp is not None and float(raw_mrp) > 0
                else round(5.0 + (idx % 20) * 2.5, 2)
            )
            inventory_rows.append(
                PharmacyInventory(
                    id=uuid.uuid4(),
                    pharmacy_id=pharmacy.id,
                    medicine_id=medicine.id,
                    stock_status=status_val,
                    quantity=qty,
                    price=unit_price,
                    price_per_unit=unit_price,
                    is_available=True,
                )
            )
        if inventory_rows:
            db.add_all(inventory_rows)
            seeded_count = len(inventory_rows)
            changed = True

    order_count = await db.scalar(
        select(func.count(MedicineOrder.id)).where(
            MedicineOrder.pharmacy_id == pharmacy.id
        )
    )
    if not order_count:
        # Sample orders belong to the owner, never to another person's account.
        customer_id = fallback_user_id

        def _order_item(idx: int, fallback_name: str, qty: int, fallback_price: float) -> dict:
            if idx < len(selected_medicines):
                med = selected_medicines[idx]
                price = float(med.mrp) if med.mrp is not None and float(med.mrp) > 0 else fallback_price
                return {
                    "medicine_id": str(med.id),
                    "name": med.brand_name,
                    "quantity": qty,
                    "unit_price": price,
                    "line_total": round(price * qty, 2),
                }
            return {
                "name": fallback_name,
                "quantity": qty,
                "unit_price": fallback_price,
                "line_total": round(fallback_price * qty, 2),
            }

        order_specs = [
            (
                "placed",
                "cod",
                "unpaid",
                "delivery",
                "Sample data: Mirpur-10, Dhaka",
                [_order_item(0, "Napa 500 mg", 2, 12.0), _order_item(2, "Seclo 20 mg", 1, 60.0)],
            ),
            (
                "ready",
                "sslcommerz",
                "paid",
                "pickup",
                None,
                [_order_item(3, "Sergel 20 mg", 2, 70.0)],
            ),
            (
                "delivered",
                "sslcommerz",
                "paid",
                "delivery",
                "Sample data: Mirpur-1, Dhaka",
                [_order_item(4, "Monas 10 mg", 1, 175.0)],
            ),
            (
                "delivered",
                "cod",
                "paid",
                "delivery",
                "Sample data: Uttara, Dhaka",
                [_order_item(1, "Ace 500 mg", 3, 12.0), _order_item(8, "Orsaline-N", 5, 6.0)],
            ),
        ]
        for o_status, pay_method, pay_status, deliv_method, address, items_list in order_specs:
            total_amt = max(10, round(sum(item["line_total"] for item in items_list)))
            db.add(
                MedicineOrder(
                    id=uuid.uuid4(),
                    user_id=customer_id,
                    pharmacy_id=pharmacy.id,
                    items=json.dumps(items_list),
                    total=total_amt,
                    status=o_status,
                    payment_status=pay_status,
                    payment_method=pay_method,
                    delivery_method=deliv_method,
                    delivery_address=address,
                    contact_phone=None,
                    demo_payment_notice="Sample data - demo, no real money.",
                )
            )
        changed = True

    today = datetime.now(timezone.utc).date()
    metric = (
        await db.execute(
            select(PharmacyDailyMetric).where(
                PharmacyDailyMetric.pharmacy_id == pharmacy.id,
                PharmacyDailyMetric.day == today,
            )
        )
    ).scalar_one_or_none()
    if metric is None:
        db.add(
            PharmacyDailyMetric(
                id=uuid.uuid4(),
                pharmacy_id=pharmacy.id,
                day=today,
                views=128,
                searches=46,
                orders=4,
                sos=1,
            )
        )
        changed = True

    if changed:
        await db.commit()
    return seeded_count


async def ensure_default_pharmacy(db: AsyncSession, user: User) -> Pharmacy:
    """Return existing pharmacy owned by user, or create a default active one."""
    pharmacy = (
        await db.execute(
            select(Pharmacy)
            .where(Pharmacy.owner_id == user.id)
            .order_by(Pharmacy.id)
            .limit(1)
        )
    ).scalar_one_or_none()
    if pharmacy is not None:
        if isinstance(db, AsyncSession):
            await ensure_pharmacy_seeded_inventory(db, pharmacy, user.id)
        return pharmacy

    owner_name = (getattr(user, "full_name", None) or "").strip() or "Owner"
    pharmacy = Pharmacy(
        id=uuid.uuid4(),
        owner_id=user.id,
        name=f"{owner_name}'s Pharmacy",
        address="Mirpur-1, Dhaka",
        area="Mirpur-1",
        city="Dhaka",
        phone=getattr(user, "phone_number", None),
        opening_hours="09:00-22:00",
        is_active=True,
        is_verified=False,
        latitude=_MIRPUR_1_LATITUDE,
        longitude=_MIRPUR_1_LONGITUDE,
        location=func.ST_SetSRID(
            func.ST_MakePoint(_MIRPUR_1_LONGITUDE, _MIRPUR_1_LATITUDE), 4326
        ),
    )
    db.add(pharmacy)
    await db.commit()
    await db.refresh(pharmacy)
    if isinstance(db, AsyncSession):
        await ensure_pharmacy_seeded_inventory(db, pharmacy, user.id)
    return pharmacy


async def _owned_pharmacy(
    db: AsyncSession,
    user: User,
    *,
    auto_provision: bool = False,
) -> Pharmacy:
    if not user.role or user.role.name not in ("pharmacy", "pharmacy_owner"):
        raise HTTPException(status_code=403, detail="Pharmacy owner role required")
    pharmacy = (
        await db.execute(
            select(Pharmacy).where(
                Pharmacy.owner_id == user.id,
                Pharmacy.is_active.is_(True),
            ).order_by(Pharmacy.id).limit(1)
        )
    ).scalar_one_or_none()
    if pharmacy is None:
        if auto_provision:
            return await ensure_default_pharmacy(db, user)
        raise HTTPException(status_code=404, detail="No pharmacy is assigned to this account")
    if auto_provision and isinstance(db, AsyncSession):
        await ensure_pharmacy_seeded_inventory(db, pharmacy, user.id)
    return pharmacy


def _pharmacy_profile(pharmacy: Pharmacy) -> dict:
    return {
        "id": str(pharmacy.id),
        "name": pharmacy.name,
        "address": pharmacy.address,
        "area": pharmacy.area,
        "city": pharmacy.city,
        "phone": pharmacy.phone,
        "opening_hours": pharmacy.opening_hours,
        "latitude": float(pharmacy.latitude) if pharmacy.latitude is not None else None,
        "longitude": float(pharmacy.longitude) if pharmacy.longitude is not None else None,
    }


@router.get("/profile", response_model=PharmacyOwnerProfile)
async def get_owner_profile(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    pharmacy = await _owned_pharmacy(db, current_user, auto_provision=True)
    return _pharmacy_profile(pharmacy)


@router.patch("/profile", response_model=PharmacyOwnerProfile)
async def update_owner_profile(
    payload: PharmacyOwnerProfileUpdate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    pharmacy = await _owned_pharmacy(db, current_user, auto_provision=True)
    updates = payload.model_dump(exclude_unset=True)
    if any(updates.get(field) is None for field in ("name", "city") if field in updates):
        raise HTTPException(status_code=422, detail="Pharmacy name and city cannot be empty")
    latitude = updates.get(
        "latitude",
        float(pharmacy.latitude) if pharmacy.latitude is not None else None,
    )
    longitude = updates.get(
        "longitude",
        float(pharmacy.longitude) if pharmacy.longitude is not None else None,
    )
    if (latitude is None) != (longitude is None):
        raise HTTPException(
            status_code=422,
            detail="Latitude and longitude must be provided or cleared together",
        )

    for field in ("name", "address", "area", "city", "phone", "opening_hours"):
        if field in updates:
            setattr(pharmacy, field, updates[field])
    if "latitude" in updates or "longitude" in updates:
        pharmacy.latitude = latitude
        pharmacy.longitude = longitude
        pharmacy.location = (
            func.ST_SetSRID(func.ST_MakePoint(longitude, latitude), 4326)
            if latitude is not None
            else None
        )
    await db.commit()
    await db.refresh(pharmacy)
    return _pharmacy_profile(pharmacy)


@router.get("/catalog", response_model=PharmacyOwnerCatalogResponse)
async def search_owner_catalog(
    q: str | None = Query(None, min_length=1),
    limit: int = Query(20, ge=1, le=100),
    offset: int = Query(0, ge=0),
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    await _owned_pharmacy(db, current_user, auto_provision=True)
    query = select(MedicineCatalog).where(MedicineCatalog.is_active.is_(True))
    if q is not None:
        search = f"%{q.strip()}%"
        query = query.where(
            or_(
                MedicineCatalog.brand_name.ilike(search),
                MedicineCatalog.generic_name.ilike(search),
                MedicineCatalog.manufacturer.ilike(search),
            )
        )
    medicines = (
        await db.execute(
            query.order_by(MedicineCatalog.brand_name).offset(offset).limit(limit)
        )
    ).scalars().all()
    return {
        "data_label": "Sample data",
        "medicines": [
            {
                "id": str(medicine.id),
                "brand_name": medicine.brand_name,
                "generic_name": medicine.generic_name,
                "manufacturer": medicine.manufacturer,
                "strength": medicine.strength,
                "dosage_form": medicine.dosage_form,
                "mrp": float(medicine.mrp) if medicine.mrp is not None else None,
                "requires_prescription": medicine.requires_prescription,
            }
            for medicine in medicines
        ],
    }


def _owner_inventory_item(inventory: PharmacyInventory, medicine: MedicineCatalog) -> dict:
    price = (
        inventory.price_per_unit
        if inventory.price_per_unit is not None
        else inventory.price
    )
    return {
        "inventory_id": str(inventory.id),
        "medicine_id": str(medicine.id),
        "brand_name": medicine.brand_name,
        "generic_name": medicine.generic_name,
        "strength": medicine.strength,
        "dosage_form": medicine.dosage_form,
        "stock_status": inventory.stock_status,
        "quantity": inventory.quantity,
        "price_per_unit": float(price) if price is not None else None,
        "last_updated": inventory.last_updated.isoformat(),
    }


@router.get("/inventory", response_model=PharmacyOwnerInventoryList)
async def list_owner_inventory(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    pharmacy = await _owned_pharmacy(db, current_user, auto_provision=True)
    rows = (
        await db.execute(
            select(PharmacyInventory, MedicineCatalog)
            .join(MedicineCatalog, MedicineCatalog.id == PharmacyInventory.medicine_id)
            .where(PharmacyInventory.pharmacy_id == pharmacy.id)
            .order_by(MedicineCatalog.brand_name)
        )
    ).all()
    return {
        "pharmacy_id": str(pharmacy.id),
        "pharmacy_name": pharmacy.name,
        "inventory": [
            _owner_inventory_item(inventory, medicine)
            for inventory, medicine in rows
        ],
    }


@router.get(
    "/inventory/{medicine_id}",
    response_model=PharmacyOwnerInventoryItem,
)
async def get_owner_inventory_item(
    medicine_id: uuid.UUID,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    pharmacy = await _owned_pharmacy(db, current_user, auto_provision=True)
    row = (
        await db.execute(
            select(PharmacyInventory, MedicineCatalog)
            .join(MedicineCatalog, MedicineCatalog.id == PharmacyInventory.medicine_id)
            .where(
                PharmacyInventory.pharmacy_id == pharmacy.id,
                PharmacyInventory.medicine_id == medicine_id,
            )
        )
    ).one_or_none()
    if row is None:
        raise HTTPException(status_code=404, detail="Inventory item not found")
    return _owner_inventory_item(*row)


@router.put(
    "/inventory/{medicine_id}",
    response_model=InventoryUpdateResponse,
)
async def update_owner_inventory_item(
    medicine_id: uuid.UUID,
    payload: PharmacyOwnerInventoryUpdate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    pharmacy = await _owned_pharmacy(db, current_user, auto_provision=True)
    return await update_pharmacy_inventory(
        pharmacy.id,
        InventoryUpdateRequest(
            medicine_id=medicine_id,
            stock_status=StockStatus(payload.stock_status),
            quantity=payload.quantity,
            price_per_unit=payload.price_per_unit,
            notes=payload.notes,
            update_source=payload.update_source,
        ),
        db,
        current_user,
    )


@router.get("/orders", response_model=PharmacyOwnerOrdersResponse)
async def list_owner_orders(
    status: str | None = Query(
        None, pattern="^(placed|accepted|ready|delivered|rejected)$"
    ),
    limit: int = Query(50, ge=1, le=100),
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    pharmacy = await _owned_pharmacy(db, current_user, auto_provision=True)
    query = select(MedicineOrder).where(
        MedicineOrder.pharmacy_id == pharmacy.id
    )
    if status is not None:
        query = query.where(MedicineOrder.status == status)
    orders = (
        await db.execute(
            query.order_by(MedicineOrder.created_at.desc()).limit(limit)
        )
    ).scalars().all()
    return {
        "data_label": "Sample data",
        "orders": [
            {
                "id": str(order.id),
                "patient_id": str(order.user_id),
                "items": json.loads(order.items),
                "total": order.total,
                "status": order.status,
                "payment_status": order.payment_status,
                "payment_method": order.payment_method,
                "delivery_method": order.delivery_method,
                "delivery_address": order.delivery_address,
                "notice": order.demo_payment_notice,
                "created_at": (
                    order.created_at.isoformat() if order.created_at else None
                ),
            }
            for order in orders
        ],
    }


async def _transition_owner_order(
    order_id: uuid.UUID,
    current_user: User,
    db: AsyncSession,
    allowed_statuses: set[str],
    next_status: str,
    notification_title: str,
    notification_message: str,
) -> dict:
    pharmacy = await _owned_pharmacy(db, current_user, auto_provision=True)
    order = (
        await db.execute(
            select(MedicineOrder)
            .where(
                MedicineOrder.id == order_id,
                MedicineOrder.pharmacy_id == pharmacy.id,
            )
            .with_for_update()
        )
    ).scalar_one_or_none()
    if order is None:
        raise HTTPException(status_code=404, detail="Order not found")
    if order.status not in allowed_statuses:
        raise HTTPException(status_code=409, detail="Order status cannot be changed")
    if (
        next_status in {"accepted", "ready", "delivered"}
        and order.payment_status != "paid"
        and getattr(order, "payment_method", "sslcommerz") != "cod"
    ):
        raise HTTPException(
            status_code=409,
            detail="Order cannot be fulfilled until payment is confirmed",
        )

    order.status = next_status
    if (
        next_status == "delivered"
        and getattr(order, "payment_method", "sslcommerz") == "cod"
    ):
        order.payment_status = "paid"
        await db.execute(
            update(PaymentTransaction)
            .where(
                PaymentTransaction.target_type == "order",
                PaymentTransaction.target_id == order.id,
                PaymentTransaction.status == "pending",
            )
            .values(status="paid")
        )
    db.add(
        DemoNotification(
            user_id=order.user_id,
            title=notification_title,
            message=notification_message,
            category="order",
            time_label="just now",
        )
    )
    await db.commit()
    return {
        "id": str(order.id),
        "status": order.status,
        "data_label": "Sample data",
    }


@router.patch("/orders/{order_id}")
async def update_owner_order_status(
    order_id: uuid.UUID,
    payload: PharmacyOwnerOrderStatusUpdate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    transitions = {
        "accepted": (
            {"placed"},
            "অর্ডার গ্রহণ করা হয়েছে / Order accepted",
            "আপনার ওষুধের অর্ডার ফার্মেসি গ্রহণ করেছে। / Your pharmacy accepted the order.",
        ),
        "ready": (
            {"accepted"},
            "অর্ডার প্রস্তুত / Order ready",
            "আপনার অর্ডার সংগ্রহের জন্য প্রস্তুত। / Your order is ready for collection.",
        ),
        "delivered": (
            {"ready"},
            "অর্ডার সম্পন্ন / Order delivered",
            "আপনার অর্ডার সম্পন্ন হয়েছে। / Your order has been delivered.",
        ),
        "rejected": (
            {"placed", "accepted"},
            "অর্ডার গ্রহণ করা যায়নি / Order rejected",
            "ফার্মেসি এই অর্ডারটি পূরণ করতে পারেনি.",
        ),
    }
    allowed_statuses, title, message = transitions[payload.status]
    if payload.status == "rejected":
        # The reason is in both halves, so each language shows it.
        reason = (payload.reason or "").strip().rstrip(".।")
        bn_reason = f" কারণ: {reason}।" if reason else ""
        en_reason = f" Reason: {reason}." if reason else ""
        message = (
            f"ফার্মেসি এই অর্ডারটি পূরণ করতে পারেনি।{bn_reason} / "
            f"The pharmacy could not fulfill this order.{en_reason}"
        )
    return await _transition_owner_order(
        order_id, current_user, db, allowed_statuses, payload.status, title, message,
    )


@router.get("/analytics/daily", response_model=PharmacyOwnerDailyAnalytics)
async def get_owner_daily_analytics(
    day: date | None = Query(None),
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    pharmacy = await _owned_pharmacy(db, current_user, auto_provision=True)
    selected_day = day or datetime.now(timezone.utc).date()
    metric = (
        await db.execute(
            select(PharmacyDailyMetric).where(
                PharmacyDailyMetric.pharmacy_id == pharmacy.id,
                PharmacyDailyMetric.day == selected_day,
            )
        )
    ).scalar_one_or_none()
    return {
        "day": selected_day.isoformat(),
        "views": metric.views if metric else 0,
        "searches": metric.searches if metric else 0,
        "orders": metric.orders if metric else 0,
        "data_label": "Sample data",
    }


@router.get("/dashboard", response_model=PharmacyOwnerDashboard)
async def get_dashboard(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    pharmacy = await _owned_pharmacy(db, current_user, auto_provision=True)
    today = datetime.now(timezone.utc).date()
    metric = (
        await db.execute(
            select(PharmacyDailyMetric).where(
                PharmacyDailyMetric.pharmacy_id == pharmacy.id,
                PharmacyDailyMetric.day == today,
            )
        )
    ).scalar_one_or_none()
    inventory_rows = (
        await db.execute(
            select(PharmacyInventory, MedicineCatalog)
            .join(MedicineCatalog, MedicineCatalog.id == PharmacyInventory.medicine_id)
            .where(PharmacyInventory.pharmacy_id == pharmacy.id)
            .order_by(MedicineCatalog.brand_name)
        )
    ).all()
    sos_rows = (
        await db.execute(
            select(SosAlert, SosResponse)
            .join(SosResponse, SosResponse.alert_id == SosAlert.id)
            .where(
                SosResponse.pharmacy_id == pharmacy.id,
                SosAlert.status != "resolved",
                or_(
                    SosResponse.status == "notified",
                    and_(
                        SosResponse.status == "accepted",
                        SosResponse.updated_at
                        >= datetime.now(timezone.utc) - timedelta(hours=24),
                    ),
                ),
            )
            .order_by(SosAlert.created_at.desc())
        )
    ).all()
    blood_requests = (
        await db.execute(
            select(BloodRequest)
            .where(BloodRequest.status == "open")
            .order_by(BloodRequest.created_at.desc())
        )
    ).scalars().all()
    last_command = (
        await db.execute(
            select(MockWhatsAppCommand)
            .where(MockWhatsAppCommand.pharmacy_id == pharmacy.id)
            .order_by(MockWhatsAppCommand.created_at.desc())
            .limit(1)
        )
    ).scalar_one_or_none()

    return {
        "data_label": "Sample data · DEMO",
        "pharmacy": {"id": str(pharmacy.id), "name": pharmacy.name},
        "owner_contact": {
            "name": current_user.full_name,
            "phone": current_user.phone_number,
        },
        "today": {
            "views": metric.views if metric else 0,
            "searches": metric.searches if metric else 0,
            "orders": metric.orders if metric else 0,
            "sos": metric.sos if metric else 0,
        },
        "inventory": [
            {
                "medicine_id": str(inventory.medicine_id),
                "name": medicine.brand_name,
                "stock_status": inventory.stock_status,
                "quantity": inventory.quantity,
                "price_per_unit": (
                    float(inventory.price_per_unit)
                    if inventory.price_per_unit is not None
                    else None
                ),
            }
            for inventory, medicine in inventory_rows
        ],
        "incoming_sos": [
            _owner_sos_payload(alert, response, pharmacy)
            for alert, response in sos_rows
            if response.status == "notified"
        ],
        "accepted_sos": [
            _owner_sos_payload(alert, response, pharmacy)
            for alert, response in sos_rows
            if response.status == "accepted"
        ],
        "incoming_blood": [
            {
                "id": str(request.id),
                "blood_group": request.blood_group,
                "location": request.location,
                "urgency": request.urgency,
                "hospital": request.hospital,
                "units_needed": request.units_needed,
            }
            for request in blood_requests
        ],
        "last_mock_command": (
            {
                "command": last_command.command,
                "reply": last_command.reply,
                "label": "Mock",
            }
            if last_command
            else {"command": None, "reply": None, "label": "Mock"}
        ),
    }


@router.post("/sos/{alert_id}/accept")
async def accept_owner_sos(
    alert_id: uuid.UUID,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    pharmacy = await _owned_pharmacy(db, current_user, auto_provision=True)
    alert = await db.get(SosAlert, alert_id, with_for_update=True)
    if alert is None or alert.status == "resolved":
        raise HTTPException(status_code=404, detail="SOS request not found")
    response = (
        await db.execute(
            select(SosResponse)
            .where(
                SosResponse.alert_id == alert_id,
                SosResponse.pharmacy_id == pharmacy.id,
            )
            .with_for_update()
        )
    ).scalar_one_or_none()
    if response is None:
        raise HTTPException(status_code=404, detail="SOS request not found")
    if response.status != "notified":
        raise HTTPException(status_code=409, detail="SOS request is no longer available")

    response.status = "accepted"
    set_responder(
        alert,
        current_user.id,
        pharmacy.name,
        pharmacy.phone or current_user.phone_number,
        "pharmacy_owner",
    )
    db.add(
        DemoNotification(
            user_id=alert.user_id,
            title="SOS সাড়া পেয়েছে / SOS responder accepted",
            message=(
                "একটি ফার্মেসি আপনার SOS অনুরোধে সাড়া দিয়েছে। / "
                "A pharmacy accepted your SOS request."
            ),
            category="sos",
            time_label="just now",
        )
    )
    await db.commit()
    position = parse_coordinates(alert.latitude, alert.longitude)
    return {
        "accepted": True,
        "status": alert.status,
        "latitude": position[0] if position else None,
        "longitude": position[1] if position else None,
        "data_label": "Sample data · DEMO",
    }


@router.post("/blood/{request_id}/accept")
async def accept_owner_blood(
    request_id: uuid.UUID,
    payload: PharmacyOwnerBloodAccept,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    await _owned_pharmacy(db, current_user, auto_provision=True)
    request = await db.get(BloodRequest, request_id, with_for_update=True)
    if request is None:
        raise HTTPException(status_code=404, detail="Blood request not found")
    if request.user_id == current_user.id:
        raise HTTPException(status_code=409, detail="Request owner cannot accept their own request")
    if request.status != "open":
        raise HTTPException(status_code=409, detail="Blood request is no longer open")

    donor_name = payload.donor_name.strip()
    donor_phone = payload.donor_phone.strip()
    if not donor_name or not donor_phone:
        raise HTTPException(status_code=422, detail="Donor name and phone are required")
    request.donor_user_id = current_user.id
    request.donor_name = donor_name
    request.donor_phone = donor_phone
    request.status = "accepted"
    notify_donor_found(db, request)
    await db.commit()
    return {
        "id": str(request.id),
        "status": request.status,
        "data_label": "Sample data · DEMO",
    }
