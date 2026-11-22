from datetime import datetime
from typing import Literal
from uuid import uuid4

from fastapi import APIRouter, HTTPException
from pydantic import BaseModel


router = APIRouter(prefix="/demo", tags=["Sample Demo"])


class Doctor(BaseModel):
    id: str
    name: str
    specialty: str
    hospital: str
    experience_years: int
    rating: float
    fee: int
    distance_km: float
    available: bool
    data_label: str = "নমুনা ডেটা · Sample data"


class DoctorList(BaseModel):
    data_label: str = "নমুনা ডেটা · Sample data"
    doctors: list[Doctor]


class AppointmentCreate(BaseModel):
    doctor_id: str
    date: str
    time: str
    consultation_type: str


class Appointment(BaseModel):
    id: str
    doctor_id: str
    doctor_name: str
    specialty: str
    date: str
    time: str
    consultation_type: str
    fee: int
    status: Literal["upcoming", "completed", "cancelled"]
    data_label: str = "নমুনা ডেটা · Sample data"


class AppointmentList(BaseModel):
    data_label: str = "নমুনা ডেটা · Sample data"
    appointments: list[Appointment]


class Notification(BaseModel):
    id: str
    title: str
    message: str
    category: Literal["appointment", "health"]
    time_label: str
    data_label: str = "নমুনা ডেটা · Sample data"


class NotificationList(BaseModel):
    data_label: str = "নমুনা ডেটা · Sample data"
    notifications: list[Notification]


class DemoPayment(BaseModel):
    appointment_id: str
    method: Literal["card", "bkash", "cash"]


DOCTORS = [
    Doctor(id="demo-doc-1", name="ডা. নমুনা ইসলাম", specialty="সাধারণ", hospital="নমুনা মেডিকেল", experience_years=12, rating=4.8, fee=800, distance_km=1.2, available=True),
    Doctor(id="demo-doc-2", name="ডা. নমুনা বেগম", specialty="সাধারণ স্ত্রীরোগ", hospital="নমুনা হাসপাতাল", experience_years=10, rating=4.7, fee=1000, distance_km=2.4, available=True),
    Doctor(id="demo-doc-3", name="ডা. নমুনা হাসান", specialty="শিশু", hospital="নমুনা চাইল্ড কেয়ার", experience_years=8, rating=4.6, fee=600, distance_km=3.1, available=False),
]

APPOINTMENTS: list[Appointment] = [
    Appointment(id="demo-appt-1", doctor_id="demo-doc-1", doctor_name="ডা. নমুনা ইসলাম", specialty="সাধারণ", date="2026-11-24", time="10:30 AM", consultation_type="ভিডিও", fee=800, status="upcoming"),
]


@router.get("/doctors", response_model=DoctorList)
async def list_demo_doctors():
    return DoctorList(doctors=DOCTORS)


@router.post("/appointments", response_model=Appointment)
async def create_demo_appointment(payload: AppointmentCreate):
    doctor = next((item for item in DOCTORS if item.id == payload.doctor_id), None)
    if doctor is None:
        raise HTTPException(status_code=404, detail="Doctor not found")
    appointment = Appointment(
        id=f"demo-appt-{uuid4()}",
        doctor_id=doctor.id,
        doctor_name=doctor.name,
        specialty=doctor.specialty,
        date=payload.date,
        time=payload.time,
        consultation_type=payload.consultation_type,
        fee=doctor.fee,
        status="upcoming",
    )
    APPOINTMENTS.append(appointment)
    return appointment


@router.get("/appointments", response_model=AppointmentList)
async def list_demo_appointments():
    return AppointmentList(appointments=APPOINTMENTS)


@router.post("/appointments/{appointment_id}/cancel", response_model=Appointment)
async def cancel_demo_appointment(appointment_id: str):
    appointment = next((item for item in APPOINTMENTS if item.id == appointment_id), None)
    if appointment is None:
        raise HTTPException(status_code=404, detail="Appointment not found")
    appointment.status = "cancelled"
    return appointment


@router.get("/notifications", response_model=NotificationList)
async def list_demo_notifications():
    return NotificationList(notifications=[
        Notification(id="demo-notif-1", title="অ্যাপয়েন্টমেন্ট রিমাইন্ডার", message="আপনার নমুনা ভিডিও পরামর্শ আগামীকাল।", category="appointment", time_label="2 hours"),
        Notification(id="demo-notif-2", title="স্বাস্থ্য সতর্কতা", message="নমুনা ডেটা: ডেঙ্গু প্রতিরোধে মশার উপদ্রব কমান।", category="health", time_label="আজ"),
    ])


@router.post("/payments/demo")
async def create_demo_payment(payload: DemoPayment):
    return {
        "payment_id": f"demo-payment-{uuid4()}",
        "appointment_id": payload.appointment_id,
        "status": "success",
        "mode": "Demo",
        "notice": "Demo payment. No real money is charged.",
        "data_label": "নমুনা ডেটা · Sample data",
    }
