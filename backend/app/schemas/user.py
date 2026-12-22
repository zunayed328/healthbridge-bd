import re
import uuid
from typing import Optional

from pydantic import BaseModel, EmailStr, Field, field_validator


class RoleResponse(BaseModel):
    id: uuid.UUID
    name: str
    description: Optional[str] = None

    model_config = {"from_attributes": True}


class UserCreate(BaseModel):
    email: EmailStr
    full_name: Optional[str] = None
    phone_number: str
    password: str = Field(min_length=8, max_length=128)
    role: str = "patient"

    @field_validator("role", mode="before")
    @classmethod
    def normalize_registration_role(cls, value: Optional[str]) -> str:
        raw = (value or "patient").strip().lower()
        if raw in ("pharmacy", "pharmacy_owner", "pharmacy owner"):
            return "pharmacy_owner"
        if raw in ("patient", "doctor"):
            return raw
        raise ValueError(
            "অবৈধ ভূমিকা / Unsupported role; choose patient, doctor, or pharmacy_owner"
        )

    @field_validator("phone_number")
    @classmethod
    def normalize_bangladesh_phone(cls, value: str) -> str:
        phone = value.strip()
        match = re.fullmatch(r"(?:\+8801|8801|01)([3-9]\d{8})", phone)
        if match is None:
            raise ValueError(
                "বাংলাদেশের বৈধ মোবাইল নম্বর দিন / "
                "Enter a valid Bangladesh mobile number"
            )
        return f"+8801{match.group(1)}"


class UserResponse(BaseModel):
    id: uuid.UUID
    email: str
    full_name: Optional[str] = None
    phone_number: Optional[str] = None
    address: Optional[str] = None
    blood_group: Optional[str] = None
    allergies: Optional[str] = None
    emergency_contact: Optional[str] = None
    avatar_url: Optional[str] = None
    is_active: bool
    is_verified: bool
    role: Optional[RoleResponse] = None

    model_config = {"from_attributes": True}


class RegistrationResponse(UserResponse):
    resend_after_seconds: int


class Token(BaseModel):
    access_token: str
    token_type: str = "bearer"
    role: Optional[str] = None


class LoginRequest(BaseModel):
    email: str = Field(..., min_length=3, max_length=255)
    identifier: Optional[str] = Field(default=None, max_length=255)
    password: str
    role: Optional[str] = Field(default=None, max_length=50)


class UserProfileUpdate(BaseModel):
    full_name: str | None = Field(default=None, max_length=255)
    phone: str | None = Field(default=None, max_length=20)
    phone_number: str | None = Field(default=None, max_length=20)
    address: str | None = Field(default=None, max_length=2000)
    blood_group: str | None = Field(default=None, max_length=10)
    allergies: str | None = Field(default=None, max_length=2000)
    emergency_contact: str | None = Field(default=None, max_length=30)
    avatar_url: str | None = Field(default=None, max_length=500)

    @field_validator("phone", "phone_number")
    @classmethod
    def normalize_phone_number(cls, value: str | None) -> str | None:
        if value is None or not value.strip():
            return None
        phone = value.strip()
        match = re.fullmatch(r"(?:\+8801|8801|01)([3-9]\d{8})", phone)
        if match is None:
            raise ValueError(
                "বাংলাদেশের বৈধ মোবাইল নম্বর দিন / "
                "Enter a valid Bangladesh mobile number"
            )
        return f"+8801{match.group(1)}"
