"""Emergency alerts that nearby app users can see and answer."""

import uuid

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.dependencies import get_current_user
from app.models.design_batch2 import SosAlert
from app.models.user import User
from app.services.sos_community import (
    community_alerts,
    community_payload,
    is_shared,
    notify_sos,
    resolve,
    role_of,
    set_responder,
)

router = APIRouter(prefix="/community", tags=["Community"])

_ROLE_NAMES = {
    "doctor": ("একজন ডাক্তার", "A doctor"),
    "pharmacy_owner": ("একটি ফার্মেসি", "A pharmacy"),
    "admin": ("একজন অ্যাডমিন", "An admin"),
}


@router.get("/sos")
async def list_community_sos(
    lat: float | None = Query(None, ge=-90, le=90),
    lng: float | None = Query(None, ge=-180, le=180),
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    if (lat is None) != (lng is None):
        raise HTTPException(422, "Both latitude and longitude are required")
    position = (lat, lng) if lat is not None else None
    return {"alerts": await community_alerts(db, current_user, position)}


@router.post("/sos/{alert_id}/respond")
async def respond_to_sos(
    alert_id: uuid.UUID,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    # The lock stops two people from both being told that they are the helper.
    alert = await db.get(SosAlert, alert_id, with_for_update=True)
    if alert is None or not is_shared(alert):
        raise HTTPException(
            404, "এই SOS আর সক্রিয় নেই / This SOS is no longer active"
        )
    if alert.user_id == current_user.id:
        raise HTTPException(
            409, "নিজের SOS-এ সাড়া দেওয়া যায় না / You cannot answer your own SOS"
        )
    if alert.status != "open":
        raise HTTPException(
            409, "আরেকজন সাড়া দিয়েছেন / Someone else is already helping"
        )
    role = role_of(current_user)
    set_responder(
        alert,
        current_user.id,
        current_user.full_name or "",
        current_user.phone_number,
        role,
    )
    bengali, english = _ROLE_NAMES.get(role, ("কাছের একজন", "Someone nearby"))
    notify_sos(
        db,
        alert.user_id,
        "SOS সাড়া পেয়েছে / SOS responder accepted",
        f"{bengali} আপনার SOS-এ সাড়া দিয়েছেন। / {english} answered your SOS.",
    )
    await db.commit()
    return community_payload(alert, current_user.id, None)


@router.post("/sos/{alert_id}/resolve")
async def resolve_own_sos(
    alert_id: uuid.UUID,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """The person who asked for help says that they are safe."""
    alert = await db.get(SosAlert, alert_id, with_for_update=True)
    if alert is None or alert.user_id != current_user.id:
        raise HTTPException(404, "SOS alert not found")
    if alert.status != "resolved":
        resolve(db, alert, by_admin=False)
        await db.commit()
    return {"id": str(alert.id), "status": alert.status}
