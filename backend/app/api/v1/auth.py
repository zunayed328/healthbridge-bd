import hashlib
import logging
import secrets
import uuid
from datetime import datetime, timedelta, timezone
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import selectinload
from app.core.database import get_db
from app.core.security import (
    get_password_hash,
    verify_password,
    create_access_token,
)
from app.core.config import settings
from app.core.email import EmailDeliveryError, create_otp, send_otp_email
from app.models.user import User, Role
from app.schemas.user import (
    LoginRequest,
    RegistrationResponse,
    Token,
    UserCreate,
    UserProfileUpdate,
    UserResponse,
)
from app.core.dependencies import get_current_user
from pydantic import BaseModel, EmailStr

router = APIRouter(prefix="/auth", tags=["Authentication"])
logger = logging.getLogger(__name__)


class OtpSendRequest(BaseModel):
    email: EmailStr


class OtpVerifyRequest(BaseModel):
    email: EmailStr
    code: str


class PasswordChangeRequest(BaseModel):
    current_password: str
    new_password: str


class PasswordResetRequest(BaseModel):
    email: EmailStr
    code: str
    new_password: str


def _otp_hash(email: str, code: str) -> str:
    return hashlib.sha256(
        f"{email}:{code}:{settings.SECRET_KEY}".encode("utf-8")
    ).hexdigest()


def _utc_now() -> datetime:
    return datetime.now(timezone.utc)


def _as_utc(value: datetime) -> datetime:
    return value.replace(tzinfo=timezone.utc) if value.tzinfo is None else value


def _issue_otp(user: User, now: datetime) -> str:
    code = create_otp()
    user.email_otp_hash = _otp_hash(user.email, code)
    user.email_otp_expires_at = now + timedelta(
        seconds=settings.OTP_EXPIRE_SECONDS
    )
    user.email_otp_last_sent_at = now
    user.email_otp_attempts = 0
    return code


async def _send_user_otp(user: User, code: str) -> bool:
    return await send_otp_email(user.email, code, recipient_name=user.full_name)


async def _send_password_reset_otp(user: User, code: str) -> bool:
    return await send_otp_email(
        user.email,
        code,
        recipient_name=user.full_name,
        purpose="password reset",
    )


@router.post("/register", response_model=RegistrationResponse, status_code=201)
async def register(
    user_data: UserCreate,
    db: AsyncSession = Depends(get_db),
):
    email = str(user_data.email).lower()
    result = await db.execute(select(User).where(User.email == email))
    existing = result.scalar_one_or_none()
    if existing:
        raise HTTPException(
            status_code=400,
            detail="ইমেইলটি নিবন্ধিত / Email already registered",
        )

    result = await db.execute(
        select(User).where(User.phone_number == user_data.phone_number)
    )
    if result.scalar_one_or_none():
        raise HTTPException(
            status_code=409,
            detail=(
                "মোবাইল নম্বরটি ইতিমধ্যে নিবন্ধিত / "
                "Phone number already registered"
            ),
        )

    result = await db.execute(
        select(Role).where(Role.name == "patient")
    )
    patient_role = result.scalar_one_or_none()

    new_user_id = uuid.uuid4()
    new_user = User(
        id=new_user_id,
        email=email,
        full_name=user_data.full_name,
        phone_number=user_data.phone_number,
        password_hash=get_password_hash(user_data.password),
        is_active=True,
        is_verified=False,
        role_id=patient_role.id if patient_role else None,
        role=patient_role,
    )
    now = _utc_now()
    code = _issue_otp(new_user, now)
    db.add(new_user)
    try:
        await db.commit()
    except IntegrityError as error:
        await db.rollback()
        raise HTTPException(
            status_code=409,
            detail=(
                "ইমেইল বা মোবাইল নম্বরটি ইতিমধ্যে নিবন্ধিত / "
                "Email or phone number already registered"
            ),
        ) from error
    result = await db.execute(
        select(User)
        .options(selectinload(User.role))
        .where(User.id == new_user_id)
    )
    new_user = result.scalar_one()

    try:
        await _send_user_otp(new_user, code)
    except EmailDeliveryError as error:
        new_user.email_otp_last_sent_at = None
        await db.commit()
        raise HTTPException(
            status_code=503,
            detail=(
                "ইমেইলে OTP পাঠানো যায়নি; কিছুক্ষণ পর আবার চেষ্টা করুন / "
                "Could not send verification email; please retry shortly"
            ),
        ) from error

    return RegistrationResponse(
        id=new_user.id,
        email=new_user.email,
        full_name=new_user.full_name,
        phone_number=new_user.phone_number,
        is_active=new_user.is_active,
        is_verified=new_user.is_verified,
        role=new_user.role,
        resend_after_seconds=settings.OTP_RESEND_COOLDOWN_SECONDS,
    )


@router.post("/login", response_model=Token)
async def login(
    credentials: LoginRequest,
    db: AsyncSession = Depends(get_db),
):
    result = await db.execute(
        select(User).where(User.email == credentials.email)
    )
    user = result.scalar_one_or_none()
    if not user or not verify_password(
        credentials.password, user.password_hash
    ):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid email or password",
        )
    token = create_access_token({"sub": str(user.id)})
    return {"access_token": token, "token_type": "bearer"}


@router.get("/me", response_model=UserResponse)
async def get_me(
    current_user: User = Depends(get_current_user),
):
    return current_user


@router.patch("/me", response_model=UserResponse)
async def update_me(
    payload: UserProfileUpdate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    changes = payload.model_dump(exclude_unset=True)
    has_phone_number = "phone_number" in changes
    has_phone = "phone" in changes
    phone_number = changes.pop("phone_number", None)
    phone = changes.pop("phone", None)
    if has_phone_number or has_phone:
        current_user.phone_number = (
            phone_number if has_phone_number else phone
        )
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


@router.post("/send-otp", include_in_schema=False)
@router.post("/otp/send")
async def send_otp(
    payload: OtpSendRequest,
    db: AsyncSession = Depends(get_db),
):
    email = str(payload.email).lower()
    user = await db.scalar(
        select(User).where(User.email == email).with_for_update()
    )
    if user is None:
        return {"message": "If the account exists, a verification email was sent."}

    now = _utc_now()
    if user.email_otp_last_sent_at is not None:
        next_allowed = _as_utc(user.email_otp_last_sent_at) + timedelta(
            seconds=settings.OTP_RESEND_COOLDOWN_SECONDS
        )
        if next_allowed > now:
            retry_after = int((next_allowed - now).total_seconds()) + 1
            raise HTTPException(
                status_code=429,
                detail=(
                    f"আবার পাঠানোর আগে অপেক্ষা করুন / "
                    f"Please wait {retry_after} seconds before resending"
                ),
                headers={"Retry-After": str(retry_after)},
            )

    code = _issue_otp(user, now)
    await db.commit()
    try:
        await _send_user_otp(user, code)
    except EmailDeliveryError as error:
        user.email_otp_last_sent_at = None
        await db.commit()
        raise HTTPException(
            status_code=503,
            detail=(
                "ইমেইলে OTP পাঠানো যায়নি; পরে আবার চেষ্টা করুন / "
                "Could not send verification email; please retry later"
            ),
        ) from error
    return {
        "message": "Verification email sent if the account is eligible.",
        "resend_after_seconds": settings.OTP_RESEND_COOLDOWN_SECONDS,
    }


@router.post("/verify-otp", include_in_schema=False)
@router.post("/otp/verify")
async def verify_otp(
    payload: OtpVerifyRequest,
    db: AsyncSession = Depends(get_db),
):
    email = str(payload.email).lower()
    user = await db.scalar(
        select(User).where(User.email == email).with_for_update()
    )
    if user is None or not user.email_otp_hash or not user.email_otp_expires_at:
        raise HTTPException(
            status_code=400,
            detail="OTP ভুল বা মেয়াদ শেষ / Invalid or expired OTP",
        )
    if user.email_otp_attempts >= settings.OTP_MAX_ATTEMPTS:
        raise HTTPException(
            status_code=429,
            detail=(
                "সর্বোচ্চ চেষ্টা অতিক্রম হয়েছে; নতুন OTP নিন / "
                "Maximum attempts reached; request a new OTP"
            ),
        )
    if _as_utc(user.email_otp_expires_at) <= _utc_now():
        raise HTTPException(
            status_code=400,
            detail="OTP ভুল বা মেয়াদ শেষ / Invalid or expired OTP",
        )
    expected_hash = _otp_hash(email, payload.code)
    if not secrets.compare_digest(user.email_otp_hash, expected_hash):
        user.email_otp_attempts += 1
        await db.commit()
        if user.email_otp_attempts >= settings.OTP_MAX_ATTEMPTS:
            raise HTTPException(
                status_code=429,
                detail=(
                    "সর্বোচ্চ চেষ্টা অতিক্রম হয়েছে; নতুন OTP নিন / "
                    "Maximum attempts reached; request a new OTP"
                ),
            )
        raise HTTPException(
            status_code=400,
            detail="OTP ভুল বা মেয়াদ শেষ / Invalid or expired OTP",
        )

    user.is_verified = True
    user.email_otp_hash = None
    user.email_otp_expires_at = None
    user.email_otp_last_sent_at = None
    user.email_otp_attempts = 0
    await db.commit()
    return {"verified": True}


@router.post("/password/change")
@router.post("/change-password")
async def change_password(
    payload: PasswordChangeRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    if not current_user.password_hash or not verify_password(payload.current_password, current_user.password_hash):
        raise HTTPException(status_code=400, detail="Current password is incorrect")
    if len(payload.new_password) < 8:
        raise HTTPException(status_code=400, detail="New password must be at least 8 characters")
    current_user.password_hash = get_password_hash(payload.new_password)
    await db.commit()
    return {"changed": True}


@router.post("/forgot-password")
async def forgot_password(
    payload: OtpSendRequest,
    db: AsyncSession = Depends(get_db),
):
    email = str(payload.email).lower()
    user = await db.scalar(
        select(User).where(User.email == email).with_for_update()
    )
    if user is None or not user.is_active:
        return {
            "message": "If the account exists, a password reset code was sent."
        }

    now = _utc_now()
    if user.email_otp_last_sent_at is not None:
        next_allowed = _as_utc(user.email_otp_last_sent_at) + timedelta(
            seconds=settings.OTP_RESEND_COOLDOWN_SECONDS
        )
        if next_allowed > now:
            return {
                "message": "If the account exists, a password reset code was sent."
            }

    code = _issue_otp(user, now)
    await db.commit()
    try:
        delivered = await _send_password_reset_otp(user, code)
        if not delivered:
            raise EmailDeliveryError("Password reset code was not delivered")
    except EmailDeliveryError as error:
        user.email_otp_last_sent_at = None
        await db.commit()
        logger.error("Password reset email was not delivered for user %s", user.id)
    return {
        "message": "If the account exists, a password reset code was sent.",
    }


@router.post("/reset-password")
async def reset_password(
    payload: PasswordResetRequest,
    db: AsyncSession = Depends(get_db),
):
    if len(payload.new_password) < 8:
        raise HTTPException(
            status_code=400,
            detail="New password must be at least 8 characters",
        )
    email = str(payload.email).lower()
    user = await db.scalar(
        select(User).where(User.email == email).with_for_update()
    )
    if user is None or not user.is_active:
        raise HTTPException(status_code=400, detail="Invalid or expired reset code")
    if not user.email_otp_hash or not user.email_otp_expires_at:
        raise HTTPException(status_code=400, detail="Invalid or expired reset code")
    if user.email_otp_attempts >= settings.OTP_MAX_ATTEMPTS:
        raise HTTPException(
            status_code=429,
            detail="Maximum attempts reached; request a new reset code",
        )
    if _as_utc(user.email_otp_expires_at) <= _utc_now():
        raise HTTPException(status_code=400, detail="Invalid or expired reset code")
    expected_hash = _otp_hash(email, payload.code)
    if not secrets.compare_digest(user.email_otp_hash, expected_hash):
        user.email_otp_attempts += 1
        await db.commit()
        if user.email_otp_attempts >= settings.OTP_MAX_ATTEMPTS:
            raise HTTPException(
                status_code=429,
                detail="Maximum attempts reached; request a new reset code",
            )
        raise HTTPException(status_code=400, detail="Invalid or expired reset code")

    user.password_hash = get_password_hash(payload.new_password)
    user.email_otp_hash = None
    user.email_otp_expires_at = None
    user.email_otp_last_sent_at = None
    user.email_otp_attempts = 0
    await db.commit()
    return {"reset": True}
