import uuid
from datetime import date

from sqlalchemy import Boolean, Date, ForeignKey, Integer, String, Text, UniqueConstraint
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column

from app.models.base import Base, TimestampMixin


class DoctorSlot(Base, TimestampMixin):
    __tablename__ = "doctor_slots"
    __table_args__ = (
        UniqueConstraint(
            "doctor_id",
            "day",
            "time",
            name="uq_doctor_slot_day_time",
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), primary_key=True, default=uuid.uuid4
    )
    doctor_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("demo_doctors.id"), nullable=False
    )
    day: Mapped[str] = mapped_column(String(10), nullable=False)
    time: Mapped[str] = mapped_column(String(20), nullable=False)
    is_booked: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)


class FamilyMember(Base, TimestampMixin):
    __tablename__ = "family_members"

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), primary_key=True, default=uuid.uuid4
    )
    user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id"), nullable=False, index=True
    )
    name: Mapped[str] = mapped_column(String(255), nullable=False)
    relationship: Mapped[str] = mapped_column(String(80), nullable=False)


class PharmacyDailyMetric(Base, TimestampMixin):
    __tablename__ = "pharmacy_daily_metrics"
    __table_args__ = (
        UniqueConstraint(
            "pharmacy_id",
            "day",
            name="uq_pharmacy_daily_metric",
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), primary_key=True, default=uuid.uuid4
    )
    pharmacy_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("pharmacies.id", ondelete="CASCADE"),
        nullable=False,
    )
    day: Mapped[date] = mapped_column(Date, nullable=False)
    views: Mapped[int] = mapped_column(Integer, default=0, nullable=False)
    searches: Mapped[int] = mapped_column(Integer, default=0, nullable=False)
    orders: Mapped[int] = mapped_column(Integer, default=0, nullable=False)
    sos: Mapped[int] = mapped_column(Integer, default=0, nullable=False)


class MockWhatsAppCommand(Base, TimestampMixin):
    __tablename__ = "mock_whatsapp_commands"

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), primary_key=True, default=uuid.uuid4
    )
    pharmacy_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("pharmacies.id", ondelete="CASCADE"),
        nullable=False,
    )
    command: Mapped[str] = mapped_column(String(200), nullable=False)
    reply: Mapped[str] = mapped_column(Text, nullable=False)
