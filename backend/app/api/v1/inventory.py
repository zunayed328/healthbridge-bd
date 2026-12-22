"""
Pharmacy Inventory API
Endpoints for viewing and updating pharmacy stock.
Stock freshness is shown on every response.
"""

from datetime import datetime, timezone
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query
from geoalchemy2.functions import ST_DWithin, ST_Distance, ST_MakePoint, ST_SetSRID
from geoalchemy2.types import Geography
from sqlalchemy import cast, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.models.inventory_event import InventoryEvent
from app.models.medicine import MedicineCatalog, PharmacyInventory
from app.core.pharmacy_metrics import increment_pharmacy_metric
from app.models.pharmacy import Pharmacy
from app.core.dependencies import get_current_user
from app.models.design_batch2 import DemoNotification, NotifyMeRequest
from app.models.user import User
from app.schemas.inventory import (
    InventoryEventResponse,
    InventoryItemResponse,
    InventoryUpdateRequest,
    InventoryUpdateResponse,
    PharmacyInventoryListResponse,
    STOCK_STATUS_MAP,
    StockStatus,
)
from app.schemas.notifications import NotifyMeResponse

router = APIRouter(prefix="/inventory", tags=["Inventory"])


def _freshness_label(last_updated: datetime) -> str:
    now = datetime.now(timezone.utc)
    timestamp = (
        last_updated.replace(tzinfo=timezone.utc)
        if last_updated.tzinfo is None
        else last_updated
    )
    seconds = max(0, int((now - timestamp).total_seconds()))
    if seconds < 60:
        return "Updated just now"
    if seconds < 3600:
        minutes = seconds // 60
        return f"Updated {minutes} minute{'s' if minutes != 1 else ''} ago"
    if seconds < 86400:
        hours = seconds // 3600
        return f"Updated {hours} hour{'s' if hours != 1 else ''} ago"
    if seconds < 604800:
        days = seconds // 86400
        return f"Updated {days} day{'s' if days != 1 else ''} ago"
    return f"Updated on {timestamp.strftime('%d %b %Y')}"


def _status_info(status: str):
    try:
        return STOCK_STATUS_MAP[StockStatus(status)]
    except ValueError:
        return STOCK_STATUS_MAP[StockStatus.UNKNOWN]


async def _notify_stock_subscribers(
    db: AsyncSession,
    medicine: MedicineCatalog,
) -> int:
    result = await db.execute(
        select(NotifyMeRequest).where(
            NotifyMeRequest.medicine_id == medicine.id,
            NotifyMeRequest.is_active.is_(True),
        )
    )
    requests = result.scalars().all()
    for request in requests:
        db.add(
            DemoNotification(
                user_id=request.user_id,
                title="ওষুধ পাওয়া যাচ্ছে / Medicine available",
                message=(
                    f"{medicine.brand_name} এখন স্টকে আছে। / "
                    f"{medicine.brand_name} is in stock now."
                ),
                category="stock",
                time_label="just now",
            )
        )
        request.is_active = False
    return len(requests)


@router.post(
    "/medicine/{medicine_id}/notify-me",
    response_model=NotifyMeResponse,
)
async def request_stock_notification(
    medicine_id: UUID,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    medicine = (
        await db.execute(
            select(MedicineCatalog).where(
                MedicineCatalog.id == medicine_id,
                MedicineCatalog.is_active.is_(True),
            )
        )
    ).scalar_one_or_none()
    if medicine is None:
        raise HTTPException(status_code=404, detail="Medicine not found")

    existing = (
        await db.execute(
            select(NotifyMeRequest).where(
                NotifyMeRequest.user_id == current_user.id,
                NotifyMeRequest.medicine_id == medicine_id,
            )
        )
    ).scalar_one_or_none()
    if existing is not None and existing.is_active:
        return {
            "medicine_id": medicine_id,
            "is_active": True,
            "already_subscribed": True,
        }

    if existing is None:
        db.add(
            NotifyMeRequest(
                user_id=current_user.id,
                medicine_id=medicine_id,
                is_active=True,
            )
        )
    else:
        existing.is_active = True
    await db.commit()
    return {
        "medicine_id": medicine_id,
        "is_active": True,
        "already_subscribed": False,
    }


def _build_inventory_item(
    inventory: PharmacyInventory,
    medicine: MedicineCatalog | None,
) -> InventoryItemResponse:
    status_info = _status_info(inventory.stock_status)
    price = inventory.price_per_unit
    if price is None:
        price = inventory.price
    return InventoryItemResponse(
        id=inventory.id,
        pharmacy_id=inventory.pharmacy_id,
        medicine_id=inventory.medicine_id,
        medicine=medicine,
        stock_status=inventory.stock_status,
        stock_status_label=status_info.label,
        stock_status_icon=status_info.icon,
        stock_status_color=status_info.color,
        quantity=inventory.quantity,
        price_per_unit=float(price) if price is not None else None,
        notes=inventory.notes,
        last_updated=inventory.last_updated,
        freshness_label=_freshness_label(inventory.last_updated),
    )


@router.get(
    "/pharmacy/{pharmacy_id}",
    response_model=PharmacyInventoryListResponse,
)
async def get_pharmacy_inventory(
    pharmacy_id: UUID,
    stock_status: str | None = Query(None),
    db: AsyncSession = Depends(get_db),
):
    pharmacy_result = await db.execute(
        select(Pharmacy).where(Pharmacy.id == pharmacy_id)
    )
    pharmacy = pharmacy_result.scalar_one_or_none()
    if pharmacy is None:
        raise HTTPException(status_code=404, detail="Pharmacy not found")
    await increment_pharmacy_metric(db, pharmacy.id, "views")
    await db.commit()

    query = select(PharmacyInventory).where(
        PharmacyInventory.pharmacy_id == pharmacy_id
    )
    if stock_status is not None:
        query = query.where(PharmacyInventory.stock_status == stock_status)
    inventory_items = (await db.execute(query)).scalars().all()

    medicine_ids = [item.medicine_id for item in inventory_items]
    medicine_map = {}
    if medicine_ids:
        medicines = (
            await db.execute(
                select(MedicineCatalog).where(MedicineCatalog.id.in_(medicine_ids))
            )
        ).scalars().all()
        medicine_map = {medicine.id: medicine for medicine in medicines}

    items = [
        _build_inventory_item(item, medicine_map.get(item.medicine_id))
        for item in inventory_items
    ]
    counts = {
        status: sum(1 for item in items if item.stock_status == status)
        for status in ("in_stock", "low_stock", "out_of_stock", "unknown")
    }
    return PharmacyInventoryListResponse(
        pharmacy_id=pharmacy.id,
        pharmacy_name=pharmacy.name,
        total_items=len(items),
        in_stock_count=counts["in_stock"],
        low_stock_count=counts["low_stock"],
        out_of_stock_count=counts["out_of_stock"],
        unknown_count=counts["unknown"],
        items=items,
        last_any_update=max(
            (item.last_updated for item in inventory_items),
            default=None,
        ),
    )


@router.get("/medicine/{medicine_id}/availability")
async def get_medicine_availability(
    medicine_id: UUID,
    lat: float = Query(...),
    lng: float = Query(...),
    radius_km: float = Query(5.0, gt=0),
    db: AsyncSession = Depends(get_db),
):
    medicine = (
        await db.execute(
            select(MedicineCatalog).where(MedicineCatalog.id == medicine_id)
        )
    ).scalar_one_or_none()
    if medicine is None:
        raise HTTPException(status_code=404, detail="Medicine not found")

    point = cast(
        ST_SetSRID(ST_MakePoint(lng, lat), 4326),
        Geography(srid=4326),
    )
    distance = ST_Distance(cast(Pharmacy.location, Geography), point) / 1000
    rows = (
        await db.execute(
            select(PharmacyInventory, Pharmacy, distance.label("distance_km"))
            .join(Pharmacy, PharmacyInventory.pharmacy_id == Pharmacy.id)
            .where(
                PharmacyInventory.medicine_id == medicine_id,
                Pharmacy.is_active.is_(True),
                ST_DWithin(
                    cast(Pharmacy.location, Geography),
                    point,
                    radius_km * 1000,
                ),
            )
            .order_by(distance.asc())
        )
    ).all()

    results = []
    for inventory, pharmacy, distance_km in rows:
        status_info = _status_info(inventory.stock_status)
        price = inventory.price_per_unit
        if price is None:
            price = inventory.price
        results.append(
            {
                "pharmacy_id": str(pharmacy.id),
                "pharmacy_name": pharmacy.name,
                "pharmacy_address": pharmacy.address,
                "stock_status": inventory.stock_status,
                "stock_status_label": status_info.label,
                "stock_status_icon": status_info.icon,
                "stock_status_color": status_info.color,
                "quantity": inventory.quantity,
                "price_per_unit": float(price) if price is not None else None,
                "freshness_label": _freshness_label(inventory.last_updated),
                "last_updated": inventory.last_updated.isoformat(),
                "latitude": float(pharmacy.latitude) if pharmacy.latitude else None,
                "longitude": float(pharmacy.longitude) if pharmacy.longitude else None,
                "distance_km": round(float(distance_km), 3),
            }
        )
    results.sort(
        key=lambda item: (
            item["distance_km"] is None,
            item["distance_km"]
            if item["distance_km"] is not None
            else float("inf"),
        )
    )
    for pharmacy_id in {row["pharmacy_id"] for row in results}:
        await increment_pharmacy_metric(db, UUID(pharmacy_id), "searches")
    if results:
        await db.commit()
    return {
        "medicine_id": str(medicine.id),
        "medicine_name": medicine.brand_name,
        "generic_name": medicine.generic_name,
        "search_radius_km": radius_km,
        "total_pharmacies_found": len(results),
        "pharmacies": results,
        "note": "Sample data - for demonstration only",
    }


@router.post(
    "/pharmacy/{pharmacy_id}/update",
    response_model=InventoryUpdateResponse,
)
async def update_pharmacy_inventory(
    pharmacy_id: UUID,
    update: InventoryUpdateRequest,
    db: AsyncSession = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    if not current_user.role or current_user.role.name not in (
        "pharmacy",
        "pharmacy_owner",
        "admin",
    ):
        raise HTTPException(status_code=403, detail="Pharmacy owner privileges required")
    pharmacy = (
        await db.execute(select(Pharmacy).where(Pharmacy.id == pharmacy_id))
    ).scalar_one_or_none()
    if pharmacy is None:
        raise HTTPException(status_code=404, detail="Pharmacy not found")
    if current_user.role.name in ("pharmacy", "pharmacy_owner") and pharmacy.owner_id != current_user.id:
        raise HTTPException(status_code=403, detail="This pharmacy is not assigned to your account")

    medicine = (
        await db.execute(
            select(MedicineCatalog).where(MedicineCatalog.id == update.medicine_id)
        )
    ).scalar_one_or_none()
    if medicine is None:
        raise HTTPException(status_code=404, detail="Medicine not found")

    inventory = (
        await db.execute(
            select(PharmacyInventory).where(
                PharmacyInventory.pharmacy_id == pharmacy_id,
                PharmacyInventory.medicine_id == update.medicine_id,
            )
        )
    ).scalar_one_or_none()
    quantity_before = inventory.quantity if inventory else None
    was_available = (
        inventory is not None
        and inventory.stock_status == StockStatus.IN_STOCK.value
        and inventory.quantity > 0
    )
    # The column cannot be empty; keep the known count when none is sent.
    new_quantity = update.quantity
    if new_quantity is None:
        new_quantity = (
            0
            if update.stock_status == StockStatus.OUT_OF_STOCK
            else (quantity_before or 0)
        )
    now = datetime.now(timezone.utc)
    if inventory is None:
        inventory = PharmacyInventory(
            pharmacy_id=pharmacy_id,
            medicine_id=update.medicine_id,
            stock_status=update.stock_status.value,
            quantity=new_quantity,
            price=update.price_per_unit,
            price_per_unit=update.price_per_unit,
            notes=update.notes,
            is_available=update.stock_status != StockStatus.OUT_OF_STOCK,
            last_updated=now,
        )
        db.add(inventory)
    else:
        inventory.stock_status = update.stock_status.value
        inventory.quantity = new_quantity
        inventory.price = update.price_per_unit
        inventory.price_per_unit = update.price_per_unit
        inventory.notes = update.notes
        inventory.is_available = update.stock_status != StockStatus.OUT_OF_STOCK
        inventory.last_updated = now

    db.add(
        InventoryEvent(
            pharmacy_id=pharmacy_id,
            medicine_id=update.medicine_id,
            event_type="stock_update",
            quantity_before=quantity_before,
            quantity_after=new_quantity,
            stock_status=update.stock_status.value,
            price_at_event=update.price_per_unit,
            update_source=update.update_source,
            notes=update.notes,
            # This column stores UTC without a time zone.
            created_at=now.replace(tzinfo=None),
        )
    )
    became_available = (
        update.stock_status == StockStatus.IN_STOCK
        and new_quantity > 0
        and not was_available
    )
    if became_available:
        await _notify_stock_subscribers(db, medicine)
    await db.commit()
    await db.refresh(inventory)
    status_info = _status_info(inventory.stock_status)
    return InventoryUpdateResponse(
        success=True,
        message=f"Stock updated for {medicine.brand_name}. Status: "
        f"{status_info.icon} {status_info.label}",
        inventory_id=inventory.id,
        medicine_id=inventory.medicine_id,
        stock_status=inventory.stock_status,
        stock_status_icon=status_info.icon,
        quantity=inventory.quantity,
        price_per_unit=(
            float(inventory.price_per_unit)
            if inventory.price_per_unit is not None
            else None
        ),
        last_updated=inventory.last_updated,
    )


@router.get(
    "/pharmacy/{pharmacy_id}/events",
    response_model=list[InventoryEventResponse],
)
async def get_inventory_events(
    pharmacy_id: UUID,
    limit: int = Query(20, ge=1, le=100),
    db: AsyncSession = Depends(get_db),
):
    pharmacy = (
        await db.execute(select(Pharmacy).where(Pharmacy.id == pharmacy_id))
    ).scalar_one_or_none()
    if pharmacy is None:
        raise HTTPException(status_code=404, detail="Pharmacy not found")
    events = (
        await db.execute(
            select(InventoryEvent)
            .where(InventoryEvent.pharmacy_id == pharmacy_id)
            .order_by(InventoryEvent.created_at.desc())
            .limit(limit)
        )
    ).scalars().all()
    return [
        InventoryEventResponse(
            id=event.id,
            event_type=event.event_type,
            stock_status=event.stock_status,
            quantity_before=event.quantity_before,
            quantity_after=event.quantity_after,
            update_source=event.update_source,
            notes=event.notes,
            created_at=event.created_at,
        )
        for event in events
    ]
