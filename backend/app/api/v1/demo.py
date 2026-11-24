import json
import uuid
from typing import Literal

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel
from sqlalchemy import select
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
    MedicineOrder,
    SosAlert,
    SosResponse,
    UserProfile,
    UserSetting,
)
from app.models.pharmacy import Pharmacy
from app.models.user import User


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


class OrderCreate(BaseModel):
    items: list[dict]
    total: int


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


class FeedbackCreate(BaseModel):
    appointment_id: str
    rating: int
    comment: str | None = None


def _doctor_payload(item: DemoDoctor) -> dict:
    return {
        "id": str(item.id), "name": item.name, "specialty": item.specialty,
        "hospital": item.hospital, "experience_years": item.experience_years,
        "rating": item.rating / 10, "fee": item.fee,
        "distance_km": item.distance_km / 10, "available": item.available,
        "data_label": "নমুনা ডেটা · Sample data",
    }


@router.get("/doctors")
async def doctors(db: AsyncSession = Depends(get_db)):
    result = await db.execute(select(DemoDoctor).order_by(DemoDoctor.distance_km))
    items = result.scalars().all()
    return {"data_label": "নমুনা ডেটা · Sample data", "doctors": [_doctor_payload(item) for item in items]}


@router.post("/appointments")
async def create_appointment(payload: AppointmentCreate, current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    doctor = await db.get(DemoDoctor, uuid.UUID(payload.doctor_id))
    if doctor is None:
        raise HTTPException(404, "Doctor not found")
    item = Appointment(user_id=current_user.id, doctor_id=doctor.id, date=payload.date, time=payload.time, consultation_type=payload.consultation_type, fee=doctor.fee, status="upcoming")
    db.add(item)
    await db.commit()
    await db.refresh(item)
    return {"id": str(item.id), "doctor_id": str(doctor.id), "doctor_name": doctor.name, "specialty": doctor.specialty, "date": item.date, "time": item.time, "consultation_type": item.consultation_type, "fee": item.fee, "status": item.status, "data_label": "নমুনা ডেটা · Sample data"}


@router.get("/appointments")
async def list_appointments(current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    result = await db.execute(select(Appointment).where(Appointment.user_id == current_user.id).order_by(Appointment.created_at.desc()))
    rows = result.scalars().all()
    output = []
    for item in rows:
        doctor = await db.get(DemoDoctor, item.doctor_id)
        output.append({"id": str(item.id), "doctor_name": doctor.name if doctor else "নমুনা ডাক্তারের তালিকা", "specialty": doctor.specialty if doctor else "", "date": item.date, "time": item.time, "consultation_type": item.consultation_type, "fee": item.fee, "status": item.status, "data_label": "নমুনা ডেটা · Sample data"})
    return {"data_label": "নমুনা ডেটা · Sample data", "appointments": output}


@router.post("/appointments/{appointment_id}/cancel")
async def cancel_appointment(appointment_id: str, current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    item = await db.get(Appointment, uuid.UUID(appointment_id))
    if item is None or item.user_id != current_user.id:
        raise HTTPException(404, "Appointment not found")
    item.status = "cancelled"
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
    result = await db.execute(select(DemoNotification).where((DemoNotification.user_id.is_(None)) | (DemoNotification.user_id == current_user.id)).order_by(DemoNotification.created_at.desc()))
    rows = result.scalars().all()
    return {"data_label": "নমুনা ডেটা · Sample data", "notifications": [{"id": str(r.id), "title": r.title, "message": r.message, "category": r.category, "time_label": r.time_label} for r in rows]}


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
    return {"data_label": "নমুনা ডেটা · Sample data", "records": [{"id": str(r.id), "record_type": r.record_type, "title": r.title, "details": r.details, "morning": r.morning, "noon": r.noon, "night": r.night, "record_date": r.record_date} for r in result.scalars().all()] }


@router.post("/records")
async def create_record(payload: RecordCreate, current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    item = HealthRecord(user_id=current_user.id, **payload.model_dump())
    db.add(item)
    await db.commit()
    await db.refresh(item)
    return {"id": str(item.id), "record_type": item.record_type, "title": item.title}


@router.patch("/records/{record_id}")
async def update_record(record_id: str, payload: RecordUpdate, current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    item = await db.get(HealthRecord, uuid.UUID(record_id))
    if item is None or item.user_id != current_user.id:
        raise HTTPException(404, "Record not found")
    for field, value in payload.model_dump(exclude_none=True).items():
        setattr(item, field, value)
    await db.commit()
    return {"id": str(item.id), "updated": True}


@router.delete("/records/{record_id}")
async def delete_record(record_id: str, current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    item = await db.get(HealthRecord, uuid.UUID(record_id))
    if item is None or item.user_id != current_user.id:
        raise HTTPException(404, "Record not found")
    await db.delete(item)
    await db.commit()
    return {"deleted": True}


@router.post("/orders")
async def create_order(payload: OrderCreate, current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    item = MedicineOrder(user_id=current_user.id, items=json.dumps(payload.items), total=payload.total, status="placed")
    db.add(item)
    await db.commit()
    await db.refresh(item)
    return {"id": str(item.id), "status": item.status, "total": item.total, "notice": "Demo payment. No real money is charged.", "data_label": "নমুনা ডেটা · Sample data"}


@router.get("/orders")
async def list_orders(current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    result = await db.execute(select(MedicineOrder).where(MedicineOrder.user_id == current_user.id).order_by(MedicineOrder.created_at.desc()))
    return {"data_label": "নমুনা ডেটা · Sample data", "orders": [{"id": str(r.id), "items": json.loads(r.items), "total": r.total, "status": r.status, "notice": r.demo_payment_notice, "created_at": r.created_at.isoformat() if r.created_at else None} for r in result.scalars().all()] }


@router.post("/sos")
async def create_sos(payload: SosCreate, current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    item = SosAlert(user_id=current_user.id, latitude=payload.latitude, longitude=payload.longitude, message=payload.message, status="open")
    db.add(item)
    await db.commit()
    await db.refresh(item)
    pharmacies = (await db.execute(select(Pharmacy).where(Pharmacy.is_active.is_(True)).limit(3))).scalars().all()
    for pharmacy in pharmacies:
        db.add(SosResponse(alert_id=item.id, pharmacy_id=pharmacy.id, status="notified"))
    await db.commit()
    return {"id": str(item.id), "status": item.status, "notified_sample_pharmacies": len(pharmacies)}


@router.get("/sos")
async def list_sos(current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    alert_result = await db.execute(select(SosAlert).where(SosAlert.user_id == current_user.id).order_by(SosAlert.created_at.desc()))
    output = []
    for alert in alert_result.scalars().all():
        responses = (await db.execute(select(SosResponse).where(SosResponse.alert_id == alert.id))).scalars().all()
        output.append({"id": str(alert.id), "status": alert.status, "message": alert.message, "responses": [{"id": str(r.id), "pharmacy_id": str(r.pharmacy_id), "status": r.status} for r in responses]})
    return {"data_label": "নমুনা ডেটা · Sample data", "alerts": output}


@router.post("/sos/{alert_id}/accept")
async def accept_sos(alert_id: str, payload: SosAccept, current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    alert = await db.get(SosAlert, uuid.UUID(alert_id))
    if alert is None:
        raise HTTPException(404, "SOS alert not found")
    response = (await db.execute(select(SosResponse).where(SosResponse.alert_id == alert.id, SosResponse.pharmacy_id == uuid.UUID(payload.pharmacy_id)).limit(1))).scalar_one_or_none()
    if response is None:
        raise HTTPException(404, "Response not found")
    response.status = "accepted"
    alert.status = "responding"
    await db.commit()
    return {"accepted": True, "status": "responding"}


@router.post("/blood")
async def create_blood(payload: BloodCreate, current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    item = BloodRequest(user_id=current_user.id, blood_group=payload.blood_group, location=payload.location, urgency=payload.urgency)
    db.add(item)
    await db.commit()
    await db.refresh(item)
    return {"id": str(item.id), "status": item.status, "blood_group": item.blood_group}


@router.get("/blood")
async def list_blood(current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    result = await db.execute(select(BloodRequest).where(BloodRequest.user_id == current_user.id).order_by(BloodRequest.created_at.desc()))
    return {"data_label": "নমুনা ডেটা · Sample data", "requests": [{"id": str(r.id), "blood_group": r.blood_group, "location": r.location, "urgency": r.urgency, "status": r.status} for r in result.scalars().all()] }


@router.post("/feedback")
async def create_feedback(payload: FeedbackCreate, current_user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    if payload.rating < 1 or payload.rating > 5:
        raise HTTPException(400, "Rating must be between 1 and 5")
    appointment = await db.get(Appointment, uuid.UUID(payload.appointment_id))
    if appointment is None or appointment.user_id != current_user.id:
        raise HTTPException(404, "Appointment not found")
    item = DoctorFeedback(user_id=current_user.id, appointment_id=appointment.id, rating=payload.rating, comment=payload.comment)
    db.add(item)
    await db.commit()
    await db.refresh(item)
    return {"id": str(item.id), "rating": item.rating, "saved": True}
