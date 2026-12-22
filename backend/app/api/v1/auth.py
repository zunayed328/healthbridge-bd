import hashlib
import logging
import secrets
import uuid
from datetime import datetime, timedelta, timezone
from fastapi import APIRouter, Depends, HTTPException, Request, status
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import selectinload
from app.core.database import get_db
from app.core.security import (
    get_password_hash,
    verify_password,
    create_access_token,
    password_fingerprint,
)
from app.core.rate_limit import (
    auth_requests,
    client_ip,
    limit_by_ip,
    login_failures,
    login_requests,
    otp_requests,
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


def _issue_token(user: User) -> str:
    return create_access_token(
        {"sub": str(user.id), "pwd": password_fingerprint(user.password_hash)}
    )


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


_ROLE_DESCRIPTIONS = {
    "patient": "Regular patient user",
    "doctor": "Doctor account",
    "pharmacy": "Pharmacy staff or owner",
    "pharmacy_owner": "Pharmacy staff or owner",
    "admin": "Platform administrator",
}


async def _ensure_role_profile(
    db: AsyncSession,
    user: User,
    role_name: str | None,
) -> None:
    """Auto-provision a default pharmacy or doctor profile on real DB sessions."""
    if not isinstance(db, AsyncSession):
        return
    if role_name in ("pharmacy", "pharmacy_owner"):
        from app.api.v1.pharmacy_owner import ensure_default_pharmacy

        await ensure_default_pharmacy(db, user)
    elif role_name == "doctor":
        from app.api.v1.doctors import ensure_default_doctor_profile

        await ensure_default_doctor_profile(db, user)


def _normalize_requested_role(raw_role: str | None) -> str | None:
    if raw_role is None:
        return None
    normalized = raw_role.strip().lower()
    if not normalized:
        return None
    if normalized in ("pharmacy", "pharmacy_owner", "pharmacy owner"):
        return "pharmacy_owner"
    return normalized


@router.post(
    "/register",
    response_model=RegistrationResponse,
    status_code=201,
    dependencies=[Depends(limit_by_ip(auth_requests))],
)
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

    requested_role = user_data.role
    result = await db.execute(
        select(Role).where(Role.name == requested_role)
    )
    target_role = result.scalar_one_or_none()
    if target_role is None:
        target_role = Role(
            id=uuid.uuid4(),
            name=requested_role,
            description=_ROLE_DESCRIPTIONS.get(
                requested_role,
                f"{requested_role} role",
            ),
        )
        db.add(target_role)
        await db.flush()

    new_user_id = uuid.uuid4()
    new_user = User(
        id=new_user_id,
        email=email,
        full_name=user_data.full_name,
        phone_number=user_data.phone_number,
        password_hash=get_password_hash(user_data.password),
        is_active=True,
        is_verified=False,
        role_id=target_role.id if target_role else None,
        role=target_role,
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
    await _ensure_role_profile(db, new_user, requested_role)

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
    request: Request = None,
):
    raw_identifier = (credentials.identifier or credentials.email).strip()
    address = client_ip(request)
    login_requests.hit(address)
    failure_key = f"{address}:{raw_identifier.lower()}"
    login_failures.check(failure_key)
    user = None
    if "@" in raw_identifier:
        result = await db.execute(
            select(User)
            .options(selectinload(User.role))
            .where(User.email == raw_identifier.lower())
        )
        user = result.scalar_one_or_none()
    else:
        try:
            normalized_phone = UserCreate.normalize_bangladesh_phone(
                raw_identifier
            )
        except ValueError:
            normalized_phone = None
        if normalized_phone is not None:
            result = await db.execute(
                select(User)
                .options(selectinload(User.role))
                .where(User.phone_number == normalized_phone)
            )
            user = result.scalar_one_or_none()

    password_is_right = bool(
        user
        and user.password_hash
        and verify_password(credentials.password, user.password_hash)
    )
    if password_is_right and not user.is_active:
        # Only someone who knows the password learns that the account exists.
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="এই অ্যাকাউন্টটি স্থগিত আছে / This account is suspended",
        )
    if not password_is_right:
        login_failures.record(failure_key)
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid email/phone or password",
        )
    login_failures.clear(failure_key)
    role_obj = getattr(user, "role", None)
    actual_role = getattr(role_obj, "name", None) or "patient"
    requested_role = _normalize_requested_role(credentials.role)
    if requested_role == "admin" and actual_role != "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="এই অ্যাকাউন্টটি অ্যাডমিন নয় / Admin privileges required",
        )
    await _ensure_role_profile(db, user, actual_role)
    token = _issue_token(user)
    user.last_login_at = _utc_now()
    await db.commit()
    return {"access_token": token, "token_type": "bearer", "role": actual_role}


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


@router.post(
    "/send-otp",
    include_in_schema=False,
    dependencies=[Depends(limit_by_ip(auth_requests))],
)
@router.post("/otp/send", dependencies=[Depends(limit_by_ip(auth_requests))])
async def send_otp(
    payload: OtpSendRequest,
    db: AsyncSession = Depends(get_db),
):
    email = str(payload.email).lower()
    user = await db.scalar(
        select(User)
        .options(selectinload(User.role))
        .where(User.email == email)
        .with_for_update()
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

    otp_requests.hit(email)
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


@router.post(
    "/verify-otp",
    include_in_schema=False,
    dependencies=[Depends(limit_by_ip(auth_requests))],
)
@router.post("/otp/verify", dependencies=[Depends(limit_by_ip(auth_requests))])
async def verify_otp(
    payload: OtpVerifyRequest,
    db: AsyncSession = Depends(get_db),
):
    email = str(payload.email).lower()
    user = await db.scalar(
        select(User)
        .options(selectinload(User.role))
        .where(User.email == email)
        .with_for_update()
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
    # The change signs out every other device; this one continues with a new token.
    return {
        "changed": True,
        "access_token": _issue_token(current_user),
        "token_type": "bearer",
    }


@router.post(
    "/forgot-password",
    dependencies=[Depends(limit_by_ip(auth_requests))],
)
async def forgot_password(
    payload: OtpSendRequest,
    db: AsyncSession = Depends(get_db),
):
    email = str(payload.email).lower()
    user = await db.scalar(
        select(User)
        .options(selectinload(User.role))
        .where(User.email == email)
        .with_for_update()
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

    try:
        otp_requests.hit(email)
    except HTTPException:
        # Same reply as for an unknown address, so accounts are not disclosed.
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


@router.post(
    "/reset-password",
    dependencies=[Depends(limit_by_ip(auth_requests))],
)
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
        select(User)
        .options(selectinload(User.role))
        .where(User.email == email)
        .with_for_update()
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
