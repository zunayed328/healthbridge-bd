from datetime import datetime, timezone
import uuid

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.dependencies import get_current_user
from app.models.clinical import (
    DoctorAppointment,
    DoctorProfile,
    Prescription,
)
from app.models.user import User
from app.services.doctor_directory import (
    NOT_PROVIDED,
    UNSET_BMDC_PREFIX,
    doctor_is_approved,
    has_real_registration_number,
    last_rejection_message,
    list_doctors,
    sync_doctor_listing,
    update_patient_booking,
)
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
    approved = doctor_is_approved(profile)
    registration_number = (
        profile.bmdc_registration_number
        if has_real_registration_number(profile)
        else ""
    )
    return {
        "id": str(profile.id),
        "user_id": str(profile.user_id),
        "doctor_name": doc_name,
        "bmdc_registration_number": registration_number,
        "bmdc_number": registration_number,
        "specialty": profile.specialty,
        "qualifications": profile.qualifications,
        "qualification": profile.qualifications,
        "chamber_address": profile.chamber_address,
        "hospital_name": profile.chamber_address,
        "consultation_fee": profile.consultation_fee,
        "experience_years": getattr(profile, "experience_years", 8),
        "available_time_slots": profile.available_time_slots,
        "verification_status": (
            "pending_admin_review"
            if profile.verification_status == "admin_approved" and not approved
            else profile.verification_status
        ),
        "is_verified": approved,
        "needs_details": not registration_number,
        "latitude": getattr(profile, "latitude", None),
        "longitude": getattr(profile, "longitude", None),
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
) -> int:
    """Add clearly labelled sample appointments when the queue is empty.

    Sample rows are never linked to a real account and never create a
    prescription: both would put invented data on a real patient's record.
    """
    existing_count = await db.scalar(
        select(func.count(DoctorAppointment.id)).where(
            DoctorAppointment.doctor_profile_id == profile.id
        )
    )
    if existing_count:
        return 0

    today_str = datetime.now(timezone.utc).date().isoformat()
    seeds = [
        ("34 yrs · Male", "Fever & body ache for 2 days", "10:30 AM", "in_person", "pending"),
        ("28 yrs · Female", "Acidity and discomfort", "11:15 AM", "video", "confirmed"),
        ("42 yrs · Male", "Seasonal sneezing", "09:30 AM", "in_person", "completed"),
    ]
    for idx, (age_gender, complaint, slot, c_type, appt_status) in enumerate(seeds):
        db.add(
            DoctorAppointment(
                id=uuid.uuid4(),
                doctor_profile_id=profile.id,
                patient_id=None,
                patient_name=f"Sample patient {idx + 1} · নমুনা ডেটা",
                patient_email=None,
                patient_age_gender=age_gender,
                chief_complaint=f"Sample data: {complaint}",
                appointment_date=today_str,
                time_slot=slot,
                consultation_type=c_type,
                status=appt_status,
            )
        )
    await db.commit()
    return len(seeds)


_REVIEWED_FIELDS = ("bmdc_registration_number", "specialty", "qualifications")


async def ensure_default_doctor_profile(
    db: AsyncSession,
    user: User,
) -> DoctorProfile:
    """Return the doctor's profile, or create an empty one awaiting review."""
    profile = await db.scalar(
        select(DoctorProfile).where(DoctorProfile.user_id == user.id)
    )
    if profile is None:
        profile = DoctorProfile(
            id=uuid.uuid4(),
            user_id=user.id,
            bmdc_registration_number=f"{UNSET_BMDC_PREFIX}{user.id}",
            specialty=NOT_PROVIDED,
            qualifications=NOT_PROVIDED,
            chamber_address=NOT_PROVIDED,
            consultation_fee=0,
            experience_years=0,
            available_time_slots=[],
            verification_status="pending_admin_review",
        )
        db.add(profile)
        await db.commit()
        await db.refresh(profile)

    if isinstance(db, AsyncSession):
        await ensure_doctor_seeded_appointments(db, profile)
    return profile


@router.get("")
async def find_doctors(
    lat: float | None = Query(None, ge=-90, le=90),
    lng: float | None = Query(None, ge=-180, le=180),
    db: AsyncSession = Depends(get_db),
):
    """Doctors a patient can book: approved doctors first, then the samples."""
    if (lat is None) != (lng is None):
        raise HTTPException(422, "Both latitude and longitude are required")
    return {"doctors": await list_doctors(db, lat, lng)}


@router.get("/my-profile")
async def get_my_doctor_profile(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    _require_doctor(current_user)
    profile = await ensure_default_doctor_profile(db, current_user)
    return {
        **_profile_payload(profile, current_user),
        "review_message": await last_rejection_message(db, profile),
    }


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
            # Real patients come before the sample rows.
            .order_by(
                DoctorAppointment.patient_id.is_(None),
                DoctorAppointment.created_at.asc(),
            )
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
        "doctor_profile": {
            **_profile_payload(profile, current_user),
            "review_message": await last_rejection_message(db, profile),
        },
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
    await update_patient_booking(db, appointment)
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
    credentials_changed = False
    for field, value in payload.model_dump(exclude_unset=True).items():
        if value is None:
            continue
        if field in _REVIEWED_FIELDS and getattr(profile, field) != value:
            credentials_changed = True
        setattr(profile, field, value)
    # An approval only covers the credentials the admin actually looked at.
    # Saving again after a rejection asks for a new review.
    if (
        credentials_changed
        or not profile.verification_status
        or profile.verification_status == "rejected"
    ):
        profile.verification_status = "pending_admin_review"
    try:
        # The sync writes to the database, so a used number can fail here too.
        await sync_doctor_listing(db, profile, current_user.full_name)
        await db.commit()
    except IntegrityError as error:
        await db.rollback()
        raise HTTPException(
            status_code=409,
            detail="This registration number is already on a profile",
        ) from error
    await db.refresh(profile)
    return _profile_payload(profile, current_user)
