import uuid
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.dependencies import get_current_user
from app.models.design_batch2 import BloodRequest, DemoNotification, SosAlert, SosResponse
from app.models.inventory_event import InventoryEvent
from app.models.medicine import MedicineCatalog, PharmacyInventory
from app.models.owner_features import MockWhatsAppCommand, PharmacyDailyMetric
from app.models.pharmacy import Pharmacy
from app.models.user import User
from app.schemas.owner_features import (
    PharmacyOwnerBloodAccept,
    PharmacyOwnerDashboard,
)

router = APIRouter(prefix="/pharmacy-owner", tags=["Pharmacy owner"])


async def _owned_pharmacy(db: AsyncSession, user: User) -> Pharmacy:
    if not user.role or user.role.name != "pharmacy":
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
        raise HTTPException(status_code=404, detail="No pharmacy is assigned to this account")
    return pharmacy


@router.get("/dashboard", response_model=PharmacyOwnerDashboard)
async def get_dashboard(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    pharmacy = await _owned_pharmacy(db, current_user)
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
                SosResponse.status == "notified",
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
            {
                "id": str(alert.id),
                "message": alert.message,
                "status": alert.status,
                "created_at": alert.created_at.isoformat(),
            }
            for alert, _response in sos_rows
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
    pharmacy = await _owned_pharmacy(db, current_user)
    alert = await db.get(SosAlert, alert_id)
    if alert is None:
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
    alert.status = "responding"
    db.add(
        DemoNotification(
            user_id=alert.user_id,
            title="SOS সাড়া পেয়েছে / SOS responder accepted",
            message="Sample data · DEMO: A sample pharmacy accepted the SOS request.",
            category="sos",
            time_label="just now",
        )
    )
    await db.commit()
    return {"accepted": True, "status": alert.status, "data_label": "Sample data · DEMO"}


@router.post("/blood/{request_id}/accept")
async def accept_owner_blood(
    request_id: uuid.UUID,
    payload: PharmacyOwnerBloodAccept,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    await _owned_pharmacy(db, current_user)
    request = await db.get(BloodRequest, request_id)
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
    await db.commit()
    return {
        "id": str(request.id),
        "status": request.status,
        "data_label": "Sample data · DEMO",
    }
