import uuid
from datetime import date

from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field
from sqlalchemy import case, func, select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.dependencies import get_current_user
from app.models.design_batch2 import (
    Appointment,
    BloodRequest,
    DemoDoctor,
    DemoNotification,
    DoctorFeedback,
    HealthRecord,
    NotificationRead,
    SosAlert,
    SosResponse,
    UserProfile,
    UserSetting,
)
from app.models.owner_features import DoctorSlot, FamilyMember
from app.models.pharmacy import Pharmacy
from app.models.user import User
from app.core.pharmacy_metrics import increment_pharmacy_metric
from app.services.doctor_directory import (
    add_booking_to_queue,
    bookable_times,
    cancel_in_queue,
    free_slot,
    list_doctors,
)
from app.services.blood_community import (
    blood_group_of,
    normal_group,
    notify_donor_found,
    tell_matching_donors,
)
from app.services.sos_community import responder_payload, set_responder
from app.services.sos_routing import (
    nearest_pharmacies,
    parse_coordinates,
    pharmacy_distance_km,
)
from app.schemas.notifications import (
    NotificationReadAllResponse,
    NotificationReadResponse,
    NotificationUnreadCountResponse,
)
from app.schemas.owner_features import (
    DoctorFeedbackResponse,
    DoctorSlotsResponse,
    FamilyMemberCreate,
    FamilyMemberResponse,
    FamilyMembersResponse,
)
from app.api.v1.orders import (
    OrderCreate,
    create_order_for_user,
    list_orders_for_user,
)


router = APIRouter(prefix="/demo", tags=["Persistent Demo"])


class ProfilePayload(BaseModel):
    name: str | None = None
    dob: str | None = None
    gender: str | None = None
    blood_group: str | None = None
    allergies: str | None = None
    chronic_conditions: str | None = None
    emergency_contact: str | None = None


class SettingsPayload(BaseModel):
    language: str = "bn"
    notifications_enabled: bool = True


class AppointmentCreate(BaseModel):
    doctor_id: str
    date: str
    time: str
    consultation_type: str


class RecordCreate(BaseModel):
    record_type: str
    title: str
    details: str | None = None
    morning: bool = False
    noon: bool = False
    night: bool = False
    record_date: str | None = None


class RecordUpdate(BaseModel):
    morning: bool | None = None
    noon: bool | None = None
    night: bool | None = None


class DemoPaymentCreate(BaseModel):
    appointment_id: uuid.UUID


class SosCreate(BaseModel):
    latitude: str | None = None
    longitude: str | None = None
    message: str | None = None


class SosAccept(BaseModel):
    pharmacy_id: str


class BloodCreate(BaseModel):
    blood_group: str
    location: str
    urgency: str
    requester_name: str | None = None
    requester_phone: str | None = None
    hospital: str | None = None
    units_needed: int = Field(default=1, ge=1, le=20)


class BloodAccept(BaseModel):
    donor_name: str | None = None
    donor_phone: str | None = None


class FeedbackCreate(BaseModel):
    appointment_id: str
    rating: int
    comment: str | None = None


def _parse_uuid(value: str, label: str) -> uuid.UUID:
    try:
        return uuid.UUID(value)
    except ValueError as error:
        raise HTTPException(422, f"Invalid {label} ID") from error


async def _ensure_doctor_slots(
    db: AsyncSession,
    doctor_id: uuid.UUID,
    day: str,
    times: list[str],
) -> None:
    initial_slots = [
        {
            "id": uuid.uuid4(),
            "doctor_id": doctor_id,
            "day": day,
            "time": time,
            "is_booked": False,
        }
        for time in times
    ]
    await db.execute(
        insert(DoctorSlot)
        .values(initial_slots)
        .on_conflict_do_nothing(index_elements=["doctor_id", "day", "time"])
    )


@router.get("/doctors/{doctor_id}/slots", response_model=DoctorSlotsResponse)
async def get_doctor_slots(
    doctor_id: uuid.UUID,
    day: date,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    doctor = await db.get(DemoDoctor, doctor_id)
    if doctor is None:
        raise HTTPException(status_code=404, detail="Doctor not found")
    day_value = day.isoformat()
    times = await bookable_times(db, doctor)
    await _ensure_doctor_slots(db, doctor_id, day_value, times)
    slots = (
        await db.execute(
            select(DoctorSlot)
            .where(DoctorSlot.doctor_id == doctor_id, DoctorSlot.day == day_value)
            .order_by(DoctorSlot.time)
        )
    ).scalars().all()
    # Times the doctor has since removed are no longer offered.
    slots = sorted(
        (slot for slot in slots if slot.time in times),
        key=lambda slot: times.index(slot.time),
    )
    await db.commit()
    return {
        "doctor_id": str(doctor_id),
        "day": day_value,
        "slots": [
            {"time": slot.time, "available": not slot.is_booked}
            for slot in slots
        ],
        "data_label": "Sample data · DEMO",
    }


@router.get("/doctors/{doctor_id}/feedback", response_model=DoctorFeedbackResponse)
async def get_doctor_feedback(
    doctor_id: uuid.UUID,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    doctor = await db.get(DemoDoctor, doctor_id)
    if doctor is None:
        raise HTTPException(status_code=404, detail="Doctor not found")
    feedback = (
        await db.execute(
            select(DoctorFeedback)
            .join(Appointment, DoctorFeedback.appointment_id == Appointment.id)
            .where(Appointment.doctor_id == doctor_id)
            .order_by(DoctorFeedback.created_at.desc())
        )
    ).scalars().all()
    return {
        "average_rating": (
            round(sum(item.rating for item in feedback) / len(feedback), 1)
            if feedback
            else None
        ),
        "count": len(feedback),
        "reviews": [
            {
                "rating": item.rating,
                "comment": item.comment,
                "created_at": item.created_at.isoformat(),
            }
            for item in feedback
        ],
        "data_label": "Sample data · DEMO",
    }


@router.get("/doctors")
async def doctors(
    db: AsyncSession = Depends(get_db),
    lat: float | None = None,
    lng: float | None = None,
):
    if (lat is None) != (lng is None):
        raise HTTPException(422, "Both latitude and longitude are required")
    if lat is not None and not -90 <= lat <= 90:
        raise HTTPException(422, "Latitude is out of range")
    if lng is not None and not -180 <= lng <= 180:
        raise HTTPException(422, "Longitude is out of range")
    return {
        "data_label": "নমুনা ডেটা · Sample data",
        "doctors": await list_doctors(db, lat, lng),
    }


@router.post("/appointments")
async def create_appointment(payload: AppointmentCreate, current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    doctor = await db.get(DemoDoctor, _parse_uuid(payload.doctor_id, "doctor"))
    if doctor is None or getattr(doctor, "is_listed", True) is False:
        raise HTTPException(404, "Doctor not found")
    try:
        appointment_day = date.fromisoformat(payload.date).isoformat()
    except ValueError as error:
        raise HTTPException(422, "Date must use YYYY-MM-DD format") from error
    times = await bookable_times(db, doctor)
    if payload.time not in times:
        raise HTTPException(409, "Doctor slot is no longer available")
    await _ensure_doctor_slots(db, doctor.id, appointment_day, times)
    slot = (
        await db.execute(
            select(DoctorSlot)
            .where(
                DoctorSlot.doctor_id == doctor.id,
                DoctorSlot.day == appointment_day,
                DoctorSlot.time == payload.time,
            )
            .with_for_update()
        )
    ).scalar_one_or_none()
    if slot is None or slot.is_booked:
        raise HTTPException(status_code=409, detail="Doctor slot is no longer available")
    slot.is_booked = True
    item = Appointment(user_id=current_user.id, doctor_id=doctor.id, date=payload.date, time=payload.time, consultation_type=payload.consultation_type, fee=doctor.fee, status="upcoming")
    db.add(item)
    await db.flush()
    await add_booking_to_queue(db, doctor, item, current_user)
    db.add(
        DemoNotification(
            user_id=current_user.id,
            title="অ্যাপয়েন্টমেন্ট বুক হয়েছে / Appointment booked",
            message=(
                f"{doctor.name} এর সাথে অ্যাপয়েন্টমেন্ট বুক হয়েছে। / "
                f"Appointment booked with {doctor.name}."
            ),
            category="appointment",
            time_label="just now",
        )
    )
    await db.commit()
    await db.refresh(item)
    return {"id": str(item.id), "doctor_id": str(doctor.id), "doctor_name": doctor.name, "specialty": doctor.specialty, "date": item.date, "time": item.time, "consultation_type": item.consultation_type, "fee": item.fee, "status": item.status, "payment_status": item.payment_status, "data_label": "নমুনা ডেটা · Sample data"}


@router.get("/appointments")
async def list_appointments(current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    result = await db.execute(select(Appointment).where(Appointment.user_id == current_user.id).order_by(Appointment.created_at.desc()))
    rows = result.scalars().all()
    output = []
    for item in rows:
        doctor = await db.get(DemoDoctor, item.doctor_id)
        output.append({"id": str(item.id), "doctor_name": doctor.name if doctor else "নমুনা ডাক্তারের তালিকা", "specialty": doctor.specialty if doctor else "", "date": item.date, "time": item.time, "consultation_type": item.consultation_type, "fee": item.fee, "status": item.status, "payment_status": item.payment_status, "data_label": "নমুনা ডেটা · Sample data"})
    return {"data_label": "নমুনা ডেটা · Sample data", "appointments": output}


@router.post("/appointments/{appointment_id}/cancel")
async def cancel_appointment(appointment_id: str, current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    item = await db.get(
        Appointment,
        _parse_uuid(appointment_id, "appointment"),
        with_for_update=True,
    )
    if item is None or item.user_id != current_user.id:
        raise HTTPException(404, "Appointment not found")
    if item.status == "cancelled":
        # Repeating a cancel must not free a slot someone else has since booked.
        return {"id": str(item.id), "status": item.status}
    if item.status != "upcoming":
        raise HTTPException(409, "Only an upcoming appointment can be cancelled")
    item.status = "cancelled"
    await free_slot(db, item)
    await cancel_in_queue(db, item.id)
    await db.commit()
    return {"id": str(item.id), "status": item.status}


@router.post("/payments/demo")
async def create_demo_payment(
    payload: DemoPaymentCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    appointment = await db.get(Appointment, payload.appointment_id)
    if appointment is None or appointment.user_id != current_user.id:
        raise HTTPException(404, "Appointment not found")
    return {
        "payment_id": f"demo-{appointment.id}",
        "status": "demo_complete",
        "notice": "Demo payment. No real money is charged.",
        "data_label": "নমুনা ডেটা · Sample data",
    }


@router.get("/notifications")
async def notifications(current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    result = await db.execute(
        select(DemoNotification)
        .where(DemoNotification.user_id == current_user.id)
        .order_by(DemoNotification.created_at.desc())
    )
    rows = result.scalars().all()
    read_result = await db.execute(
        select(NotificationRead.notification_id).where(
            NotificationRead.user_id == current_user.id
        )
    )
    read_ids = set(read_result.scalars().all())
    return {
        "data_label": "নমুনা ডেটা · Sample data",
        "unread_count": sum(row.id not in read_ids for row in rows),
        "notifications": [
            {
                "id": str(row.id),
                "title": row.title,
                "message": row.message,
                "category": row.category,
                "time_label": row.time_label,
                "is_read": row.id in read_ids,
            }
            for row in rows
        ],
    }


@router.get(
    "/notifications/unread-count",
    response_model=NotificationUnreadCountResponse,
)
async def unread_notification_count(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    read_ids = select(NotificationRead.notification_id).where(
        NotificationRead.user_id == current_user.id
    )
    count = await db.scalar(
        select(func.count(DemoNotification.id)).where(
            DemoNotification.user_id == current_user.id,
            ~DemoNotification.id.in_(read_ids),
        )
    )
    return {"unread_count": count or 0}


@router.post(
    "/notifications/{notification_id}/read",
    response_model=NotificationReadResponse,
)
async def mark_notification_read(
    notification_id: uuid.UUID,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    notification = await db.get(DemoNotification, notification_id)
    if notification is None or notification.user_id != current_user.id:
        raise HTTPException(404, "Notification not found")

    read_result = await db.execute(
        select(NotificationRead).where(
            NotificationRead.user_id == current_user.id,
            NotificationRead.notification_id == notification.id,
        )
    )
    read_state = read_result.scalar_one_or_none()
    if read_state is None:
        db.add(
            NotificationRead(
                user_id=current_user.id,
                notification_id=notification.id,
            )
        )
        await db.commit()
    return {"id": notification.id, "is_read": True}


@router.post(
    "/notifications/read-all",
    response_model=NotificationReadAllResponse,
)
async def mark_all_notifications_read(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    read_ids = select(NotificationRead.notification_id).where(
        NotificationRead.user_id == current_user.id
    )
    result = await db.execute(
        select(DemoNotification.id).where(
            DemoNotification.user_id == current_user.id,
            ~DemoNotification.id.in_(read_ids),
        )
    )
    unread_ids = result.scalars().all()
    for notification_id in unread_ids:
        db.add(
            NotificationRead(
                user_id=current_user.id,
                notification_id=notification_id,
            )
        )
    if unread_ids:
        await db.commit()
    return {"read_count": len(unread_ids)}


@router.get("/profile")
@router.put("/profile")
async def profile(payload: ProfilePayload | None = None, current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    result = await db.execute(select(UserProfile).where(UserProfile.user_id == current_user.id))
    item = result.scalar_one_or_none()
    if payload is not None:
        if item is None:
            item = UserProfile(user_id=current_user.id)
            db.add(item)
        for field, value in payload.model_dump().items():
            setattr(item, field, value)
        await db.commit()
        await db.refresh(item)
    if item is None:
        return {"user_id": str(current_user.id), "name": current_user.full_name}
    return {"user_id": str(item.user_id), "name": item.name or current_user.full_name, "dob": item.dob, "gender": item.gender, "blood_group": item.blood_group, "allergies": item.allergies, "chronic_conditions": item.chronic_conditions, "emergency_contact": item.emergency_contact}


@router.get("/settings")
@router.put("/settings")
async def settings(payload: SettingsPayload | None = None, current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    result = await db.execute(select(UserSetting).where(UserSetting.user_id == current_user.id))
    item = result.scalar_one_or_none()
    if payload is not None:
        if item is None:
            item = UserSetting(user_id=current_user.id)
            db.add(item)
        item.language = payload.language
        item.notifications_enabled = payload.notifications_enabled
        await db.commit()
        await db.refresh(item)
    if item is None:
        return {"language": "bn", "notifications_enabled": True}
    return {"language": item.language, "notifications_enabled": item.notifications_enabled}


@router.get("/records")
async def list_records(record_type: str | None = None, current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    query = select(HealthRecord).where(HealthRecord.user_id == current_user.id)
    if record_type:
        query = query.where(HealthRecord.record_type == record_type)
    result = await db.execute(query.order_by(HealthRecord.created_at.desc()))
    return {
        "data_label": "নমুনা ডেটা · Sample data",
        "records": [
            {
                "id": str(r.id),
                "record_type": r.record_type,
                "title": r.title,
                "details": r.details,
                "morning": r.morning,
                "noon": r.noon,
                "night": r.night,
                "record_date": r.record_date,
                "created_at": (
                    r.created_at.isoformat()
                    if getattr(r, "created_at", None)
                    else None
                ),
            }
            for r in result.scalars().all()
        ],
    }


@router.get("/family", response_model=FamilyMembersResponse)
async def list_family_members(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    members = (
        await db.execute(
            select(FamilyMember)
            .where(FamilyMember.user_id == current_user.id)
            .order_by(FamilyMember.created_at)
        )
    ).scalars().all()
    return {
        "data_label": "Sample data · DEMO",
        "members": [
            {
                "id": str(member.id),
                "name": member.name,
                "relationship": member.relationship,
            }
            for member in members
        ],
    }


@router.post(
    "/family",
    status_code=201,
    response_model=FamilyMemberResponse,
)
async def create_family_member(
    payload: FamilyMemberCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    item = FamilyMember(
        user_id=current_user.id,
        name=payload.name.strip(),
        relationship=payload.relationship.strip(),
    )
    db.add(item)
    await db.commit()
    await db.refresh(item)
    return {
        "id": str(item.id),
        "name": item.name,
        "relationship": item.relationship,
        "data_label": "Sample data · DEMO",
    }


@router.delete("/family/{member_id}")
async def delete_family_member(
    member_id: uuid.UUID,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    member = await db.get(FamilyMember, member_id)
    if member is None or member.user_id != current_user.id:
        raise HTTPException(status_code=404, detail="Family member not found")
    await db.delete(member)
    await db.commit()
    return {"deleted": True}


@router.post("/records")
async def create_record(payload: RecordCreate, current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    item = HealthRecord(user_id=current_user.id, **payload.model_dump())
    db.add(item)
    await db.commit()
    await db.refresh(item)
    return {
        "id": str(item.id),
        "record_type": item.record_type,
        "title": item.title,
        "details": item.details,
        "morning": item.morning,
        "noon": item.noon,
        "night": item.night,
        "record_date": item.record_date,
        "created_at": (
            item.created_at.isoformat()
            if getattr(item, "created_at", None)
            else None
        ),
    }


@router.patch("/records/{record_id}")
async def update_record(record_id: str, payload: RecordUpdate, current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    item = await db.get(HealthRecord, _parse_uuid(record_id, "record"))
    if item is None or item.user_id != current_user.id:
        raise HTTPException(404, "Record not found")
    for field, value in payload.model_dump(exclude_none=True).items():
        setattr(item, field, value)
    await db.commit()
    return {"id": str(item.id), "updated": True}


@router.delete("/records/{record_id}")
async def delete_record(record_id: str, current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    item = await db.get(HealthRecord, _parse_uuid(record_id, "record"))
    if item is None or item.user_id != current_user.id:
        raise HTTPException(404, "Record not found")
    await db.delete(item)
    await db.commit()
    return {"deleted": True}


@router.post("/orders")
async def create_order(payload: OrderCreate, current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    return await create_order_for_user(payload, current_user, db)


@router.get("/orders")
async def list_orders(current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    return await list_orders_for_user(current_user, db)


def _sos_response_payload(
    response: SosResponse,
    pharmacy: Pharmacy,
    distance_km: float | None,
) -> dict:
    return {
        "id": str(response.id),
        "pharmacy_id": str(pharmacy.id),
        "status": response.status,
        "pharmacy_name": pharmacy.name,
        "pharmacy_area": pharmacy.area,
        "pharmacy_phone": pharmacy.phone,
        "latitude": float(pharmacy.latitude) if pharmacy.latitude is not None else None,
        "longitude": float(pharmacy.longitude) if pharmacy.longitude is not None else None,
        "distance_km": distance_km,
        # Without an owner account nobody can see or answer the alert in the app.
        "can_respond_in_app": pharmacy.owner_id is not None,
    }


@router.post("/sos")
async def create_sos(payload: SosCreate, current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    position = parse_coordinates(payload.latitude, payload.longitude)
    item = SosAlert(
        user_id=current_user.id,
        latitude=str(position[0])[:30] if position else None,
        longitude=str(position[1])[:30] if position else None,
        message=payload.message,
        status="open",
        requester_name=getattr(current_user, "full_name", None),
        requester_phone=getattr(current_user, "phone_number", None),
    )
    db.add(item)
    await db.commit()
    await db.refresh(item)
    chosen = await nearest_pharmacies(db, position)
    responses = []
    for pharmacy, distance_km in chosen:
        has_owner = pharmacy.owner_id is not None
        response = SosResponse(
            id=uuid.uuid4(),
            alert_id=item.id,
            pharmacy_id=pharmacy.id,
            status="notified" if has_owner else "listed",
        )
        db.add(response)
        responses.append(_sos_response_payload(response, pharmacy, distance_km))
        if has_owner:
            await increment_pharmacy_metric(db, pharmacy.id, "sos")
            distance = f" ({distance_km} km)" if distance_km is not None else ""
            db.add(
                DemoNotification(
                    user_id=pharmacy.owner_id,
                    title="নতুন SOS অনুরোধ / New SOS request",
                    message=(
                        f"আপনার ফার্মেসির কাছে একজন সাহায্য চেয়েছেন{distance}। / "
                        f"Someone near your pharmacy asked for help{distance}."
                    ),
                    category="sos",
                    time_label="just now",
                )
            )
    await db.commit()
    return {
        "id": str(item.id),
        "status": item.status,
        "notified_sample_pharmacies": sum(
            response["can_respond_in_app"] for response in responses
        ),
        "used_location": position is not None,
        "responses": responses,
        "data_label": "Sample data",
    }


@router.get("/sos")
async def list_sos(current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    alert_result = await db.execute(select(SosAlert).where(SosAlert.user_id == current_user.id).order_by(SosAlert.created_at.desc()))
    alerts = alert_result.scalars().all()
    responses: dict[uuid.UUID, list[dict]] = {}
    if alerts:
        positions = {
            alert.id: parse_coordinates(alert.latitude, alert.longitude)
            for alert in alerts
        }
        rows = (
            await db.execute(
                select(SosResponse, Pharmacy)
                .join(Pharmacy, Pharmacy.id == SosResponse.pharmacy_id)
                .where(SosResponse.alert_id.in_(positions))
            )
        ).all()
        for response, pharmacy in rows:
            distance_km = pharmacy_distance_km(positions[response.alert_id], pharmacy)
            responses.setdefault(response.alert_id, []).append(
                _sos_response_payload(response, pharmacy, distance_km)
            )
    output = [
        {
            "id": str(alert.id),
            "status": alert.status,
            "message": alert.message,
            "created_at": alert.created_at.isoformat() if alert.created_at else None,
            "used_location": positions[alert.id] is not None,
            "responder": responder_payload(alert, with_phone=True),
            "resolved_at": alert.resolved_at.isoformat() if alert.resolved_at else None,
            "responses": sorted(
                responses.get(alert.id, []),
                key=lambda item: (
                    item["distance_km"] is None,
                    item["distance_km"] or 0,
                ),
            ),
        }
        for alert in alerts
    ]
    return {"data_label": "নমুনা ডেটা · Sample data", "alerts": output}


@router.post("/sos/{alert_id}/accept")
async def accept_sos(alert_id: str, payload: SosAccept, current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    pharmacy_id = _parse_uuid(payload.pharmacy_id, "pharmacy")
    # Accepting tells a person in danger that help is coming, so only the
    # owner of the notified pharmacy may do it.
    pharmacy = await db.get(Pharmacy, pharmacy_id)
    if pharmacy is None or pharmacy.owner_id != current_user.id:
        raise HTTPException(403, "Only the notified pharmacy can accept this SOS")
    alert = await db.get(SosAlert, _parse_uuid(alert_id, "SOS alert"))
    if alert is None or alert.status == "resolved":
        raise HTTPException(404, "SOS alert not found")
    response = (await db.execute(select(SosResponse).where(SosResponse.alert_id == alert.id, SosResponse.pharmacy_id == pharmacy_id).limit(1))).scalar_one_or_none()
    if response is None:
        raise HTTPException(404, "Response not found")
    was_accepted = response.status == "accepted"
    response.status = "accepted"
    set_responder(
        alert,
        current_user.id,
        getattr(pharmacy, "name", None) or "",
        getattr(pharmacy, "phone", None)
        or getattr(current_user, "phone_number", None),
        "pharmacy_owner",
    )
    if not was_accepted:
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
    return {"accepted": True, "status": "responding"}


@router.post("/blood")
async def create_blood(payload: BloodCreate, current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    profile_result = await db.execute(
        select(UserProfile).where(UserProfile.user_id == current_user.id)
    )
    profile = profile_result.scalar_one_or_none()
    item = BloodRequest(
        user_id=current_user.id,
        blood_group=payload.blood_group,
        location=payload.location,
        urgency=payload.urgency,
        requester_name=(
            payload.requester_name
            or (profile.name if profile else None)
            or current_user.full_name
        ),
        requester_phone=(
            payload.requester_phone
            or current_user.phone_number
            or (profile.emergency_contact if profile else None)
        ),
        hospital=payload.hospital,
        units_needed=payload.units_needed,
        status="open",
    )
    db.add(item)
    await db.flush()
    await tell_matching_donors(db, item)
    await db.commit()
    await db.refresh(item)
    return {
        **_blood_request_payload(item, current_user.id),
        "data_label": "নমুনা ডেটা · Sample data",
    }


def _blood_request_payload(
    item: BloodRequest,
    current_user_id: uuid.UUID,
    viewer_blood_group: str | None = None,
) -> dict:
    is_requester = str(item.user_id) == str(current_user_id)
    is_donor = (
        item.donor_user_id is not None
        and str(item.donor_user_id) == str(current_user_id)
    )
    is_participant = is_requester or is_donor
    response = {
        "id": str(item.id),
        "blood_group": item.blood_group,
        "location": item.location,
        "urgency": item.urgency,
        "hospital": item.hospital,
        "units_needed": item.units_needed,
        "status": item.status,
        "requester_name": item.requester_name,
        "is_requester": is_requester,
        "is_donor": is_donor,
        "matches_my_group": (
            not is_requester
            and viewer_blood_group is not None
            and viewer_blood_group == normal_group(item.blood_group)
        ),
        "created_at": (
            item.created_at.isoformat()
            if getattr(item, "created_at", None)
            else None
        ),
        "can_accept": item.status == "open" and not is_requester,
        "data_label": "নমুনা ডেটা · Sample data",
    }
    if is_requester:
        response["requester_phone"] = item.requester_phone
        if item.status in ("accepted", "fulfilled"):
            response["donor_name"] = item.donor_name
            response["donor_phone"] = item.donor_phone
    elif is_donor:
        response["requester_phone"] = item.requester_phone
        response["donor_name"] = item.donor_name
        response["donor_phone"] = item.donor_phone
    return response


@router.get("/blood")
async def list_blood(current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    """Everyone's requests: the ones that still need a donor come first."""
    result = await db.execute(
        select(BloodRequest)
        .order_by(
            case((BloodRequest.status == "open", 0), else_=1),
            BloodRequest.created_at.desc(),
        )
        .limit(200)
    )
    my_group = await blood_group_of(db, current_user)
    return {
        "data_label": "নমুনা ডেটা · Sample data",
        "my_blood_group": my_group,
        "requests": [
            _blood_request_payload(request, current_user.id, my_group)
            for request in result.scalars().all()
        ],
    }


@router.post("/blood/{request_id}/accept")
async def accept_blood_request(
    request_id: str,
    payload: BloodAccept,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    try:
        request_uuid = uuid.UUID(request_id)
    except ValueError as error:
        raise HTTPException(400, "Invalid request UUID") from error

    item = await db.get(BloodRequest, request_uuid, with_for_update=True)
    if item is None:
        raise HTTPException(404, "Blood request not found")
    if str(item.user_id) == str(current_user.id):
        raise HTTPException(409, "Request owner cannot accept their own request")
    if item.status != "open":
        raise HTTPException(409, "Blood request is no longer open")

    donor_name = (payload.donor_name or current_user.full_name or "").strip()
    donor_phone = (payload.donor_phone or current_user.phone_number or "").strip()
    if not donor_name or not donor_phone:
        raise HTTPException(400, "Donor name and phone are required")

    item.donor_user_id = current_user.id
    item.donor_name = donor_name
    item.donor_phone = donor_phone
    item.status = "accepted"
    notify_donor_found(db, item)
    await db.commit()
    return _blood_request_payload(item, current_user.id)


@router.post("/blood/{request_id}/fulfill")
async def fulfill_blood_request(
    request_id: str,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    try:
        request_uuid = uuid.UUID(request_id)
    except ValueError as error:
        raise HTTPException(400, "Invalid request UUID") from error

    item = await db.get(BloodRequest, request_uuid)
    if item is None or str(item.user_id) != str(current_user.id):
        raise HTTPException(404, "Blood request not found")
    if item.status != "accepted":
        raise HTTPException(409, "Only accepted requests can be fulfilled")
    item.status = "fulfilled"
    await db.commit()
    return _blood_request_payload(item, current_user.id)


@router.post("/feedback")
async def create_feedback(payload: FeedbackCreate, current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    if payload.rating < 1 or payload.rating > 5:
        raise HTTPException(400, "Rating must be between 1 and 5")
    appointment = await db.get(Appointment, _parse_uuid(payload.appointment_id, "appointment"))
    if appointment is None or appointment.user_id != current_user.id:
        raise HTTPException(404, "Appointment not found")
    item = DoctorFeedback(user_id=current_user.id, appointment_id=appointment.id, rating=payload.rating, comment=payload.comment)
    db.add(item)
    await db.commit()
    await db.refresh(item)
    return {"id": str(item.id), "rating": item.rating, "saved": True}
