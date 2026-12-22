import uuid
from pathlib import Path

from fastapi import APIRouter, Depends, File, HTTPException, UploadFile, status
from sqlalchemy import delete, or_, select, update
from sqlalchemy.exc import IntegrityError, SQLAlchemyError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.core.database import get_db
from app.core.dependencies import get_current_user
from app.models.design_batch2 import (
    Appointment,
    BloodRequest,
    DemoNotification,
    DoctorFeedback,
    HealthRecord,
    MedicineOrder,
    NotificationRead,
    NotifyMeRequest,
    SosAlert,
    SosResponse,
    UserProfile,
    UserSetting,
)
from app.models.chat import ChatSession
from app.services.doctor_directory import hide_doctor_listing
from app.models.clinical import DoctorAppointment, DoctorProfile, Prescription
from app.models.owner_features import FamilyMember
from app.models.pharmacy import Pharmacy
from app.models.user import User
from app.schemas.user import UserProfileUpdate, UserResponse

router = APIRouter(prefix="/users", tags=["Users"])

MAX_AVATAR_BYTES = 5 * 1024 * 1024
_AVATAR_TYPES = (
    (b"\xff\xd8\xff", ".jpg", "image/jpeg"),
    (b"\x89PNG\r\n\x1a\n", ".png", "image/png"),
)


def _avatar_format(content: bytes) -> tuple[str, str] | None:
    for signature, extension, media_type in _AVATAR_TYPES:
        if content.startswith(signature):
            return extension, media_type
    if (
        len(content) >= 12
        and content.startswith(b"RIFF")
        and content[8:12] == b"WEBP"
    ):
        return ".webp", "image/webp"
    return None


def _avatar_file_path(avatar_url: str | None) -> Path | None:
    prefix = "/uploads/avatars/"
    if not avatar_url or not avatar_url.startswith(prefix):
        return None
    filename = avatar_url.removeprefix(prefix)
    if not filename or Path(filename).name != filename:
        return None
    return Path(settings.UPLOADS_DIR) / "avatars" / filename


@router.put("/me", response_model=UserResponse)
async def update_me(
    payload: UserProfileUpdate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    changes = payload.model_dump(exclude_unset=True)
    if "phone" in changes:
        current_user.phone_number = changes.pop("phone")
    for field, value in changes.items():
        setattr(current_user, field, value)
    try:
        await db.commit()
    except IntegrityError as error:
        await db.rollback()
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Phone number is already registered",
        ) from error
    await db.refresh(current_user)
    return current_user


@router.post("/me/avatar", response_model=UserResponse)
async def upload_avatar(
    file: UploadFile = File(...),
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    content = await file.read(MAX_AVATAR_BYTES + 1)
    if len(content) > MAX_AVATAR_BYTES:
        raise HTTPException(status_code=413, detail="Avatar must be 5 MB or smaller")
    detected_format = _avatar_format(content)
    if detected_format is None:
        raise HTTPException(
            status_code=415,
            detail="Avatar must be a JPEG, PNG, or WebP image",
        )

    extension, expected_type = detected_format
    if file.content_type not in (None, "application/octet-stream", expected_type):
        raise HTTPException(
            status_code=415,
            detail="Uploaded image content does not match its media type",
        )

    avatar_directory = Path(settings.UPLOADS_DIR) / "avatars"
    avatar_directory.mkdir(parents=True, exist_ok=True)
    filename = f"{uuid.uuid4().hex}{extension}"
    destination = avatar_directory / filename
    destination.write_bytes(content)
    old_avatar = _avatar_file_path(current_user.avatar_url)
    current_user.avatar_url = f"/uploads/avatars/{filename}"
    try:
        await db.commit()
    except SQLAlchemyError:
        destination.unlink(missing_ok=True)
        raise
    await db.refresh(current_user)
    if old_avatar is not None and old_avatar != destination:
        old_avatar.unlink(missing_ok=True)
    return current_user


@router.delete("/me", status_code=status.HTTP_204_NO_CONTENT)
async def delete_me(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    avatar = _avatar_file_path(current_user.avatar_url)
    appointment_ids = select(Appointment.id).where(
        Appointment.user_id == current_user.id
    )
    await db.execute(
        delete(DoctorFeedback).where(
            or_(
                DoctorFeedback.user_id == current_user.id,
                DoctorFeedback.appointment_id.in_(appointment_ids),
            )
        )
    )
    notification_ids = select(DemoNotification.id).where(
        DemoNotification.user_id == current_user.id
    )
    await db.execute(
        delete(NotificationRead).where(
            or_(
                NotificationRead.user_id == current_user.id,
                NotificationRead.notification_id.in_(notification_ids),
            )
        )
    )
    await db.execute(
        delete(DemoNotification).where(
            DemoNotification.user_id == current_user.id
        )
    )
    sos_alert_ids = select(SosAlert.id).where(
        SosAlert.user_id == current_user.id
    )
    await db.execute(
        delete(SosResponse).where(SosResponse.alert_id.in_(sos_alert_ids))
    )
    # Someone who still waits for blood needs a new donor.
    await db.execute(
        update(BloodRequest)
        .where(
            BloodRequest.donor_user_id == current_user.id,
            BloodRequest.status == "accepted",
        )
        .values(status="open")
    )
    await db.execute(
        update(BloodRequest)
        .where(BloodRequest.donor_user_id == current_user.id)
        .values(donor_user_id=None, donor_name=None, donor_phone=None)
    )
    await db.execute(
        update(SosAlert)
        .where(SosAlert.responder_id == current_user.id)
        .values(
            responder_id=None, responder_name="Former user", responder_phone=None
        )
    )
    await db.execute(
        delete(BloodRequest).where(BloodRequest.user_id == current_user.id)
    )
    await db.execute(
        delete(SosAlert).where(SosAlert.user_id == current_user.id)
    )
    await db.execute(
        delete(Appointment).where(Appointment.user_id == current_user.id)
    )
    await db.execute(
        delete(HealthRecord).where(HealthRecord.user_id == current_user.id)
    )
    await db.execute(
        delete(MedicineOrder).where(MedicineOrder.user_id == current_user.id)
    )
    await db.execute(
        delete(NotifyMeRequest).where(
            NotifyMeRequest.user_id == current_user.id
        )
    )
    await db.execute(
        delete(FamilyMember).where(FamilyMember.user_id == current_user.id)
    )
    await db.execute(
        delete(UserProfile).where(UserProfile.user_id == current_user.id)
    )
    await db.execute(
        delete(UserSetting).where(UserSetting.user_id == current_user.id)
    )
    # The database removes the messages with their session.
    await db.execute(
        delete(ChatSession).where(ChatSession.user_id == current_user.id)
    )
    # Medical records written about this person go with the account.
    await db.execute(
        delete(Prescription).where(Prescription.patient_id == current_user.id)
    )
    await db.execute(
        update(DoctorAppointment)
        .where(DoctorAppointment.patient_id == current_user.id)
        .values(
            patient_id=None,
            patient_name="Deleted user",
            patient_email=None,
            patient_age_gender=None,
            chief_complaint="Removed with the account",
        )
    )
    await hide_doctor_listing(db, current_user.id)
    # A doctor's prescriptions belong to their patients, so the profile row
    # stays as an anonymous, unapproved record.
    await db.execute(
        update(DoctorProfile)
        .where(DoctorProfile.user_id == current_user.id)
        .values(
            bmdc_registration_number=f"NOT-PROVIDED-{current_user.id}",
            qualifications="Not provided",
            chamber_address="Not provided",
            available_time_slots=[],
            verification_status="rejected",
        )
    )
    await db.execute(
        update(Pharmacy)
        .where(Pharmacy.owner_id == current_user.id)
        .values(owner_id=None, phone=None, is_active=False, is_verified=False)
    )
    current_user.email = f"deleted-{current_user.id}@deleted.invalid"
    current_user.full_name = None
    current_user.phone_number = None
    current_user.address = None
    current_user.blood_group = None
    current_user.allergies = None
    current_user.emergency_contact = None
    current_user.avatar_url = None
    current_user.password_hash = None
    current_user.firebase_uid = None
    current_user.email_otp_hash = None
    current_user.email_otp_expires_at = None
    current_user.email_otp_last_sent_at = None
    current_user.email_otp_attempts = 0
    current_user.is_active = False
    await db.commit()
    if avatar is not None:
        avatar.unlink(missing_ok=True)
