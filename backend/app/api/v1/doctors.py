import uuid

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.dependencies import get_current_user
from app.models.clinical import DoctorProfile
from app.models.user import User
from app.schemas.clinical import DoctorProfileCreate, DoctorProfileUpdate

router = APIRouter(prefix="/doctors", tags=["Doctor profiles"])


def _require_doctor(user: User) -> None:
    if not user.role or user.role.name != "doctor":
        raise HTTPException(status_code=403, detail="Doctor account required")


def _profile_payload(profile: DoctorProfile) -> dict:
    return {
        "id": str(profile.id),
        "user_id": str(profile.user_id),
        "bmdc_registration_number": profile.bmdc_registration_number,
        "specialty": profile.specialty,
        "qualifications": profile.qualifications,
        "chamber_address": profile.chamber_address,
        "consultation_fee": profile.consultation_fee,
        "available_time_slots": profile.available_time_slots,
        "verification_status": profile.verification_status,
        "notice": (
            "Registration details are self-reported. Admin review does not itself "
            "certify BMDC authenticity."
        ),
    }


async def ensure_default_doctor_profile(
    db: AsyncSession,
    user: User,
) -> DoctorProfile:
    """Return existing doctor profile for user, or create a default pending one."""
    profile = await db.scalar(
        select(DoctorProfile).where(DoctorProfile.user_id == user.id)
    )
    if profile is not None:
        return profile

    bmdc_code = f"PENDING-{str(user.id)[:8].upper()}"
    profile = DoctorProfile(
        id=uuid.uuid4(),
        user_id=user.id,
        bmdc_registration_number=bmdc_code,
        specialty="General Medicine",
        qualifications="MBBS",
        chamber_address="Mirpur-1, Dhaka",
        consultation_fee=500,
        available_time_slots=["Sat-Thu 10:00-13:00", "Sat-Thu 17:00-21:00"],
        verification_status="pending_admin_review",
    )
    db.add(profile)
    await db.commit()
    await db.refresh(profile)
    return profile


@router.get("/my-profile")
async def get_my_doctor_profile(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    _require_doctor(current_user)
    profile = await ensure_default_doctor_profile(db, current_user)
    return _profile_payload(profile)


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
    return _profile_payload(profile)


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
        raise HTTPException(status_code=404, detail="Doctor profile not found")
    for field, value in payload.model_dump(exclude_unset=True).items():
        if value is not None:
            setattr(profile, field, value)
    if profile.verification_status != "pending_admin_review":
        profile.verification_status = "pending_admin_review"
    try:
        await db.commit()
    except IntegrityError as error:
        await db.rollback()
        raise HTTPException(
            status_code=409,
            detail="This registration number is already on a profile",
        ) from error
    await db.refresh(profile)
    return _profile_payload(profile)
