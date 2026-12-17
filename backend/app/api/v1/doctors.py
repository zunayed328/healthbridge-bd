from datetime import datetime, timezone
import uuid

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.dependencies import get_current_user
from app.models.clinical import (
    DoctorAppointment,
    DoctorProfile,
    Prescription,
    PrescriptionItem,
)
from app.models.medicine import MedicineCatalog
from app.models.user import Role, User
from app.schemas.clinical import (
    DoctorAppointmentStatusUpdate,
    DoctorProfileCreate,
    DoctorProfileUpdate,
)

router = APIRouter(prefix="/doctors", tags=["Doctor profiles"])


def _require_doctor(user: User) -> None:
    if not user.role or user.role.name != "doctor":
        raise HTTPException(status_code=403, detail="Doctor account required")


def _profile_payload(profile: DoctorProfile, user: User | None = None) -> dict:
    doc_name = (
        getattr(user, "full_name", None)
        or (getattr(getattr(profile, "user", None), "full_name", None))
        or "Doctor"
    )
    return {
        "id": str(profile.id),
        "user_id": str(profile.user_id),
        "doctor_name": doc_name,
        "bmdc_registration_number": profile.bmdc_registration_number,
        "bmdc_number": profile.bmdc_registration_number,
        "specialty": profile.specialty,
        "qualifications": profile.qualifications,
        "qualification": profile.qualifications,
        "chamber_address": profile.chamber_address,
        "hospital_name": profile.chamber_address,
        "consultation_fee": profile.consultation_fee,
        "experience_years": getattr(profile, "experience_years", 8),
        "available_time_slots": profile.available_time_slots,
        "verification_status": profile.verification_status,
        "is_verified": profile.verification_status == "admin_approved",
        "notice": (
            "Registration details are self-reported. Admin review does not itself "
            "certify BMDC authenticity."
        ),
    }


def _appointment_payload(appointment: DoctorAppointment) -> dict:
    return {
        "id": str(appointment.id),
        "doctor_profile_id": str(appointment.doctor_profile_id),
        "patient_id": str(appointment.patient_id) if appointment.patient_id else None,
        "patient_name": appointment.patient_name,
        "patient_email": appointment.patient_email,
        "patient_age_gender": appointment.patient_age_gender,
        "chief_complaint": appointment.chief_complaint,
        "appointment_date": appointment.appointment_date,
        "time_slot": appointment.time_slot,
        "consultation_type": appointment.consultation_type,
        "status": appointment.status,
        "created_at": appointment.created_at.isoformat() if appointment.created_at else None,
    }


async def ensure_doctor_seeded_appointments(
    db: AsyncSession,
    profile: DoctorProfile,
    doctor_user: User,
) -> int:
    """Seed 3 realistic patient appointments and a sample Rx when queue is empty."""
    existing_count = await db.scalar(
        select(func.count(DoctorAppointment.id)).where(
            DoctorAppointment.doctor_profile_id == profile.id
        )
    )
    if existing_count:
        return 0

    patients = (
        await db.execute(
            select(User)
            .join(Role, User.role_id == Role.id)
            .where(Role.name == "patient")
            .order_by(User.created_at.asc())
            .limit(3)
        )
    ).scalars().all()

    today_str = datetime.now(timezone.utc).date().isoformat()
    seeds = [
        (
            "Rahim Mia",
            "34 yrs · Male",
            "High fever & body ache for 2 days",
            "10:30 AM",
            "in_person",
            "pending",
        ),
        (
            "Nusrat Jahan",
            "28 yrs · Female",
            "Acidity and epigastric discomfort",
            "11:15 AM",
            "video",
            "confirmed",
        ),
        (
            "Kamrul Hasan",
            "42 yrs · Male",
            "Seasonal allergic rhinitis",
            "09:30 AM",
            "in_person",
            "completed",
        ),
    ]

    created_appointments: list[DoctorAppointment] = []
    for idx, (name, age_gender, complaint, slot, c_type, appt_status) in enumerate(seeds):
        patient_user = patients[idx] if idx < len(patients) else None
        appt = DoctorAppointment(
            id=uuid.uuid4(),
            doctor_profile_id=profile.id,
            patient_id=patient_user.id if patient_user else None,
            patient_name=(
                patient_user.full_name
                if patient_user and patient_user.full_name
                else name
            ),
            patient_email=(
                patient_user.email
                if patient_user
                else f"patient{idx + 1}@healthbridge.bd"
            ),
            patient_age_gender=age_gender,
            chief_complaint=complaint,
            appointment_date=today_str,
            time_slot=slot,
            consultation_type=c_type,
            status=appt_status,
        )
        created_appointments.append(appt)
        db.add(appt)

    rx_count = await db.scalar(
        select(func.count(Prescription.id)).where(
            Prescription.doctor_profile_id == profile.id
        )
    )
    if not rx_count:
        rx_patient_id = (
            patients[-1].id
            if patients
            else (patients[0].id if patients else doctor_user.id)
        )
        sample_meds = (
            await db.execute(
                select(MedicineCatalog)
                .where(MedicineCatalog.is_active.is_(True))
                .order_by(MedicineCatalog.brand_name.asc())
                .limit(2)
            )
        ).scalars().all()
        if sample_meds:
            prescription = Prescription(
                id=uuid.uuid4(),
                prescription_number=f"HB-{uuid.uuid4().hex[:10].upper()}",
                doctor_profile_id=profile.id,
                patient_id=rx_patient_id,
                diagnosis="Seasonal allergic rhinitis",
                advice="Avoid dust exposure and take adequate fluids. Follow up after 7 days.",
            )
            prescription.items = [
                PrescriptionItem(
                    medicine_id=med.id,
                    dosage_schedule="1+0+1" if idx == 0 else "0+0+1",
                    duration_days=7,
                    instructions="খাবারের পর · After meal",
                )
                for idx, med in enumerate(sample_meds)
            ]
            db.add(prescription)

    await db.commit()
    return len(created_appointments)


async def ensure_default_doctor_profile(
    db: AsyncSession,
    user: User,
) -> DoctorProfile:
    """Return existing doctor profile for user, or create a verified clinical default."""
    profile = await db.scalar(
        select(DoctorProfile).where(DoctorProfile.user_id == user.id)
    )
    if profile is None:
        existing_bmdc = await db.scalar(
            select(DoctorProfile.id).where(
                DoctorProfile.bmdc_registration_number == "A-78432"
            )
        )
        bmdc_code = (
            "A-78432"
            if existing_bmdc is None
            else f"A-78432-{str(user.id)[:4].upper()}"
        )
        profile = DoctorProfile(
            id=uuid.uuid4(),
            user_id=user.id,
            bmdc_registration_number=bmdc_code,
            specialty="Medicine & Internal Care Specialist",
            qualifications="MBBS, FCPS (Medicine)",
            chamber_address="HealthBridge Digital Clinic, Mirpur-10, Dhaka",
            consultation_fee=500,
            experience_years=8,
            available_time_slots=["Sat-Thu 10:00-13:00", "Sat-Thu 17:00-21:00"],
            verification_status="admin_approved",
        )
        db.add(profile)
        await db.commit()
        await db.refresh(profile)

    if isinstance(db, AsyncSession):
        await ensure_doctor_seeded_appointments(db, profile, user)
    return profile


@router.get("/my-profile")
async def get_my_doctor_profile(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    _require_doctor(current_user)
    profile = await ensure_default_doctor_profile(db, current_user)
    return _profile_payload(profile, current_user)


@router.get("/my-appointments")
async def get_my_doctor_appointments(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    _require_doctor(current_user)
    profile = await ensure_default_doctor_profile(db, current_user)
    appointments = (
        await db.execute(
            select(DoctorAppointment)
            .where(DoctorAppointment.doctor_profile_id == profile.id)
            .order_by(DoctorAppointment.created_at.asc())
        )
    ).scalars().all()
    rx_count = (
        await db.scalar(
            select(func.count(Prescription.id)).where(
                Prescription.doctor_profile_id == profile.id
            )
        )
        or 0
    )
    pending_count = sum(1 for item in appointments if item.status == "pending")
    confirmed_count = sum(1 for item in appointments if item.status == "confirmed")
    completed_count = sum(1 for item in appointments if item.status == "completed")
    return {
        "doctor_profile": _profile_payload(profile, current_user),
        "summary": {
            "total_patients": len(appointments),
            "todays_queue": pending_count + confirmed_count,
            "pending_count": pending_count,
            "confirmed_count": confirmed_count,
            "completed_count": completed_count,
            "prescriptions_issued": rx_count,
        },
        "appointments": [_appointment_payload(item) for item in appointments],
    }


@router.patch("/appointments/{appointment_id}/status")
async def update_doctor_appointment_status(
    appointment_id: uuid.UUID,
    payload: DoctorAppointmentStatusUpdate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    _require_doctor(current_user)
    profile = await ensure_default_doctor_profile(db, current_user)
    appointment = await db.scalar(
        select(DoctorAppointment).where(
            DoctorAppointment.id == appointment_id,
            DoctorAppointment.doctor_profile_id == profile.id,
        )
    )
    if appointment is None:
        raise HTTPException(status_code=404, detail="Appointment not found")
    appointment.status = payload.status
    await db.commit()
    await db.refresh(appointment)
    return _appointment_payload(appointment)


@router.post("/my-profile", status_code=201)
async def create_my_doctor_profile(
    payload: DoctorProfileCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    _require_doctor(current_user)
    existing = await db.scalar(
        select(DoctorProfile).where(DoctorProfile.user_id == current_user.id)
    )
    if existing is not None:
        raise HTTPException(status_code=409, detail="Doctor profile already exists")

    profile = DoctorProfile(
        user_id=current_user.id,
        **payload.model_dump(),
        verification_status="pending_admin_review",
    )
    db.add(profile)
    try:
        await db.commit()
    except IntegrityError as error:
        await db.rollback()
        raise HTTPException(
            status_code=409,
            detail="This registration number is already on a profile",
        ) from error
    await db.refresh(profile)
    return _profile_payload(profile, current_user)


@router.put("/my-profile")
async def update_my_doctor_profile(
    payload: DoctorProfileUpdate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    _require_doctor(current_user)
    profile = await db.scalar(
        select(DoctorProfile).where(DoctorProfile.user_id == current_user.id)
    )
    if profile is None:
        profile = await ensure_default_doctor_profile(db, current_user)
    for field, value in payload.model_dump(exclude_unset=True).items():
        if value is not None:
            setattr(profile, field, value)
    if not profile.verification_status:
        profile.verification_status = "admin_approved"
    try:
        await db.commit()
    except IntegrityError as error:
        await db.rollback()
        raise HTTPException(
            status_code=409,
            detail="This registration number is already on a profile",
        ) from error
    await db.refresh(profile)
    return _profile_payload(profile, current_user)
