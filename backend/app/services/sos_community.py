"""Emergency alerts as other people see them, and who is helping."""

import uuid
from datetime import datetime, timedelta, timezone

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.geo import haversine_km
from app.models.design_batch2 import DemoNotification, SosAlert, SosResponse
from app.models.pharmacy import Pharmacy
from app.models.user import User
from app.services.sos_routing import MAX_DISTANCE_KM, parse_coordinates

ACTIVE_STATUSES = ("open", "responding")
# An older alert is no longer an emergency that strangers should act on.
SHARED_FOR = timedelta(hours=24)
_SCAN_LIMIT = 200


def role_of(user: User) -> str:
    name = getattr(getattr(user, "role", None), "name", None) or "patient"
    return "pharmacy_owner" if name == "pharmacy" else name


def set_responder(
    alert: SosAlert, user_id: uuid.UUID, name: str, phone: str | None, role: str
) -> None:
    """Mark the alert as answered. The first helper stays the named one."""
    alert.status = "responding"
    if getattr(alert, "responder_name", None):
        return
    alert.responder_id = user_id
    alert.responder_name = (name or "").strip()[:255] or "HealthBridge user"
    alert.responder_phone = phone
    alert.responder_role = role
    alert.responded_at = datetime.now(timezone.utc)


def responder_payload(alert: SosAlert, *, with_phone: bool) -> dict | None:
    if not alert.responder_name:
        return None
    return {
        "name": alert.responder_name,
        "role": alert.responder_role,
        "phone": alert.responder_phone if with_phone else None,
        "responded_at": _iso(alert.responded_at),
    }


def _iso(value: datetime | None) -> str | None:
    return value.isoformat() if value else None


def community_payload(
    alert: SosAlert, viewer_id: uuid.UUID, viewer_position: tuple | None
) -> dict:
    position = parse_coordinates(alert.latitude, alert.longitude)
    helping = alert.responder_id is not None and alert.responder_id == viewer_id
    return {
        "id": str(alert.id),
        "message": alert.message,
        "status": alert.status,
        "created_at": _iso(alert.created_at),
        "requester_name": alert.requester_name,
        "distance_km": (
            round(haversine_km(*position, *viewer_position), 2)
            if position and viewer_position
            else None
        ),
        "responder": responder_payload(alert, with_phone=False),
        "is_responder": helping,
        "can_respond": alert.status == "open",
        # The phone and the exact place are only for the person who helps.
        "requester_phone": alert.requester_phone if helping else None,
        "latitude": position[0] if position and helping else None,
        "longitude": position[1] if position and helping else None,
    }


def admin_payload(alert: SosAlert, requester: User | None) -> dict:
    position = parse_coordinates(alert.latitude, alert.longitude)
    return {
        "id": str(alert.id),
        "message": alert.message,
        "status": alert.status,
        "created_at": _iso(alert.created_at),
        "resolved_at": _iso(alert.resolved_at),
        "requester_name": alert.requester_name
        or getattr(requester, "full_name", None),
        "requester_phone": alert.requester_phone
        or getattr(requester, "phone_number", None),
        "latitude": position[0] if position else None,
        "longitude": position[1] if position else None,
        "responder": responder_payload(alert, with_phone=True),
    }


async def community_alerts(
    db: AsyncSession, viewer: User, viewer_position: tuple | None
) -> list[dict]:
    """Other people's active alerts near the viewer, newest first."""
    pharmacies = (
        await db.execute(select(Pharmacy).where(Pharmacy.owner_id == viewer.id))
    ).scalars().all()
    told_directly = select(SosResponse.alert_id).where(
        SosResponse.pharmacy_id.in_([pharmacy.id for pharmacy in pharmacies])
    )
    if viewer_position is None:
        for pharmacy in pharmacies:
            viewer_position = parse_coordinates(pharmacy.latitude, pharmacy.longitude)
            if viewer_position:
                break
    query = (
        select(SosAlert)
        .where(
            SosAlert.user_id != viewer.id,
            SosAlert.status.in_(ACTIVE_STATUSES),
            SosAlert.created_at >= datetime.now(timezone.utc) - SHARED_FOR,
        )
        .order_by(SosAlert.created_at.desc())
        .limit(_SCAN_LIMIT)
    )
    if pharmacies:
        # Those are already in the pharmacy's own list.
        query = query.where(SosAlert.id.not_in(told_directly))
    alerts = (await db.execute(query)).scalars().all()
    items = [community_payload(alert, viewer.id, viewer_position) for alert in alerts]
    return [
        item
        for item in items
        if item["is_responder"]
        or item["distance_km"] is None
        or item["distance_km"] <= MAX_DISTANCE_KM
    ]


def is_shared(alert: SosAlert) -> bool:
    created = alert.created_at
    return alert.status in ACTIVE_STATUSES and (
        created is None or created >= datetime.now(timezone.utc) - SHARED_FOR
    )


def resolve(db: AsyncSession, alert: SosAlert, *, by_admin: bool) -> None:
    alert.status = "resolved"
    alert.resolved_at = datetime.now(timezone.utc)
    if by_admin:
        notify_sos(
            db,
            alert.user_id,
            "SOS সমাধান হয়েছে / SOS resolved",
            "একজন অ্যাডমিন আপনার SOS সমাধান হয়েছে বলে চিহ্নিত করেছেন। এখনও বিপদে থাকলে ৯৯৯-এ কল করুন। / "
            "An admin marked your SOS as resolved. If you are still in danger, call 999.",
        )
    if alert.responder_id is not None:
        notify_sos(
            db,
            alert.responder_id,
            "SOS সমাধান হয়েছে / SOS resolved",
            "আপনি যে SOS-এ সাড়া দিয়েছিলেন তা সমাধান হয়েছে। / "
            "The SOS you answered is resolved.",
        )


def notify_sos(
    db: AsyncSession, user_id: uuid.UUID, title: str, message: str
) -> None:
    db.add(
        DemoNotification(
            user_id=user_id,
            title=title,
            message=message,
            category="sos",
            time_label="just now",
        )
    )
