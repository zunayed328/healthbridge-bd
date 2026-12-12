import uuid
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select
from sqlalchemy.orm import selectinload
from app.core.database import get_db
from app.core.security import (
    get_password_hash,
    verify_password,
    create_access_token,
)
from app.models.user import User, Role
from app.schemas.user import UserCreate, UserResponse, Token, LoginRequest
from app.core.dependencies import get_current_user
from pydantic import BaseModel
import secrets
import time

router = APIRouter(prefix="/auth", tags=["Authentication"])
_demo_otps: dict[str, tuple[str, float]] = {}


class OtpSendRequest(BaseModel):
    email: str


class OtpVerifyRequest(BaseModel):
    email: str
    code: str


class PasswordChangeRequest(BaseModel):
    current_password: str
    new_password: str


@router.post("/register", response_model=UserResponse, status_code=201)
async def register(
    user_data: UserCreate,
    db: AsyncSession = Depends(get_db),
):
    result = await db.execute(
        select(User).where(User.email == user_data.email)
    )
    existing = result.scalar_one_or_none()
    if existing:
        raise HTTPException(
            status_code=400,
            detail="Email already registered",
        )

    result = await db.execute(
        select(Role).where(Role.name == "patient")
    )
    patient_role = result.scalar_one_or_none()

    new_user_id = uuid.uuid4()
    new_user = User(
        id=new_user_id,
        email=user_data.email,
        full_name=user_data.full_name,
        phone_number=user_data.phone_number,
        password_hash=get_password_hash(user_data.password),
        is_active=True,
        is_verified=False,
        role_id=patient_role.id if patient_role else None,
        role=patient_role,
    )
    db.add(new_user)
    await db.commit()
    result = await db.execute(
        select(User)
        .options(selectinload(User.role))
        .where(User.id == new_user_id)
    )
    new_user = result.scalar_one()
    return UserResponse(
        id=new_user.id,
        email=new_user.email,
        full_name=new_user.full_name,
        phone_number=new_user.phone_number,
        is_active=new_user.is_active,
        is_verified=new_user.is_verified,
        role=new_user.role,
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


@router.post("/send-otp", include_in_schema=False)
@router.post("/otp/send")
async def send_demo_otp(payload: OtpSendRequest):
    code = f"{secrets.randbelow(1000000):06d}"
    _demo_otps[payload.email.lower()] = (code, time.time() + 300)
    return {
        "message": "Demo OTP sent",
        "demo_code": code,
        "data_label": "Demo OTP",
    }


@router.post("/verify-otp", include_in_schema=False)
@router.post("/otp/verify")
async def verify_demo_otp(payload: OtpVerifyRequest):
    entry = _demo_otps.get(payload.email.lower())
    if entry is None or entry[1] < time.time() or not secrets.compare_digest(entry[0], payload.code):
        raise HTTPException(status_code=400, detail="Invalid or expired demo OTP")
    _demo_otps.pop(payload.email.lower(), None)
    return {"verified": True, "data_label": "Demo OTP"}


@router.post("/password/change")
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
