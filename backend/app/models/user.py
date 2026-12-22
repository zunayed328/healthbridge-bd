import uuid
from datetime import datetime
from sqlalchemy import String, Boolean, DateTime, ForeignKey, Integer, Text
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column, relationship
from app.models.base import Base, TimestampMixin


class Role(Base, TimestampMixin):
    __tablename__ = "roles"

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
    )
    name: Mapped[str] = mapped_column(
        String(50), unique=True, nullable=False
    )
    description: Mapped[str] = mapped_column(
        Text, nullable=True
    )

    users: Mapped[list["User"]] = relationship(
        back_populates="role"
    )

    def __repr__(self):
        return f"<Role {self.name}>"


class User(Base, TimestampMixin):
    __tablename__ = "users"

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
    )
    firebase_uid: Mapped[str] = mapped_column(
        String(128), unique=True, nullable=True, index=True
    )
    email: Mapped[str] = mapped_column(
        String(255), unique=True, nullable=False, index=True
    )
    full_name: Mapped[str] = mapped_column(
        String(255), nullable=True
    )
    phone_number: Mapped[str] = mapped_column(
        String(20), nullable=True, unique=True, index=True
    )
    address: Mapped[str] = mapped_column(Text, nullable=True)
    blood_group: Mapped[str] = mapped_column(String(10), nullable=True)
    allergies: Mapped[str] = mapped_column(Text, nullable=True)
    emergency_contact: Mapped[str] = mapped_column(String(30), nullable=True)
    avatar_url: Mapped[str] = mapped_column(String(500), nullable=True)
    email_otp_hash: Mapped[str] = mapped_column(String(64), nullable=True)
    email_otp_expires_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=True
    )
    email_otp_last_sent_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=True
    )
    email_otp_attempts: Mapped[int] = mapped_column(
        Integer, default=0, nullable=False
    )
    last_login_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=True
    )
    is_active: Mapped[bool] = mapped_column(
        Boolean, default=True, nullable=False
    )
    is_verified: Mapped[bool] = mapped_column(
        Boolean, default=False, nullable=False
    )
    password_hash: Mapped[str] = mapped_column(
        String(255), nullable=True
    )
    role_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("roles.id"),
        nullable=True,
    )

    role: Mapped["Role"] = relationship(
        back_populates="users"
    )

    def __repr__(self):
        return f"<User {self.email}>"
