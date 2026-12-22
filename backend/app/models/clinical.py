import uuid

from sqlalchemy import Float, ForeignKey, Integer, String, Text, UniqueConstraint
from sqlalchemy.dialects.postgresql import JSONB, UUID
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.models.base import Base, TimestampMixin


class DoctorProfile(Base, TimestampMixin):
    __tablename__ = "doctor_profiles"
    __table_args__ = (
        UniqueConstraint("user_id", name="uq_doctor_profiles_user_id"),
        UniqueConstraint(
            "bmdc_registration_number",
            name="uq_doctor_profiles_bmdc_registration_number",
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), primary_key=True, default=uuid.uuid4
    )
    user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"),
        nullable=False,
    )
    bmdc_registration_number: Mapped[str] = mapped_column(String(100), nullable=False)
    specialty: Mapped[str] = mapped_column(String(150), nullable=False)
    qualifications: Mapped[str] = mapped_column(Text, nullable=False)
    chamber_address: Mapped[str] = mapped_column(Text, nullable=False)
    consultation_fee: Mapped[int] = mapped_column(Integer, nullable=False)
    experience_years: Mapped[int] = mapped_column(
        Integer, nullable=False, default=8, server_default="8"
    )
    available_time_slots: Mapped[list[str]] = mapped_column(
        JSONB, nullable=False, default=list
    )
    verification_status: Mapped[str] = mapped_column(
        String(40), nullable=False, default="pending_admin_review"
    )
    latitude: Mapped[float | None] = mapped_column(Float, nullable=True)
    longitude: Mapped[float | None] = mapped_column(Float, nullable=True)

    prescriptions: Mapped[list["Prescription"]] = relationship(
        back_populates="doctor",
        cascade="all, delete-orphan",
    )
    appointments: Mapped[list["DoctorAppointment"]] = relationship(
        back_populates="doctor",
        cascade="all, delete-orphan",
    )
    user: Mapped["User"] = relationship()


class DoctorAppointment(Base, TimestampMixin):
    __tablename__ = "doctor_appointments"

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), primary_key=True, default=uuid.uuid4
    )
    doctor_profile_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("doctor_profiles.id", ondelete="CASCADE"),
        nullable=False,
        index=True,
    )
    patient_id: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("users.id", ondelete="SET NULL"),
        nullable=True,
        index=True,
    )
    # The patient's own appointment, when it was booked in the app.
    booking_id: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("design_appointments.id", ondelete="SET NULL"),
        unique=True,
        nullable=True,
    )
    patient_name: Mapped[str] = mapped_column(String(255), nullable=False)
    patient_email: Mapped[str | None] = mapped_column(String(255), nullable=True)
    patient_age_gender: Mapped[str | None] = mapped_column(String(80), nullable=True)
    chief_complaint: Mapped[str] = mapped_column(Text, nullable=False)
    appointment_date: Mapped[str] = mapped_column(String(20), nullable=False)
    time_slot: Mapped[str] = mapped_column(String(40), nullable=False)
    consultation_type: Mapped[str] = mapped_column(
        String(30), nullable=False, default="in_person"
    )
    status: Mapped[str] = mapped_column(
        String(30), nullable=False, default="pending"
    )

    doctor: Mapped[DoctorProfile] = relationship(back_populates="appointments")
    patient: Mapped["User | None"] = relationship(foreign_keys=[patient_id])


class Prescription(Base, TimestampMixin):
    __tablename__ = "prescriptions"
    __table_args__ = (
        UniqueConstraint(
            "prescription_number",
            name="uq_prescriptions_prescription_number",
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), primary_key=True, default=uuid.uuid4
    )
    prescription_number: Mapped[str] = mapped_column(
        String(40), nullable=False
    )
    doctor_profile_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("doctor_profiles.id", ondelete="RESTRICT"),
        nullable=False, index=True,
    )
    patient_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id", ondelete="RESTRICT"),
        nullable=False, index=True,
    )
    diagnosis: Mapped[str | None] = mapped_column(Text, nullable=True)
    advice: Mapped[str | None] = mapped_column(Text, nullable=True)

    doctor: Mapped[DoctorProfile] = relationship(back_populates="prescriptions")
    patient: Mapped["User"] = relationship(foreign_keys=[patient_id])
    items: Mapped[list["PrescriptionItem"]] = relationship(
        back_populates="prescription",
        cascade="all, delete-orphan",
    )


class PrescriptionItem(Base):
    __tablename__ = "prescription_items"

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), primary_key=True, default=uuid.uuid4
    )
    prescription_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("prescriptions.id", ondelete="CASCADE"),
        nullable=False, index=True,
    )
    medicine_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("medicine_catalog.id", ondelete="RESTRICT"),
        nullable=False, index=True,
    )
    dosage_schedule: Mapped[str] = mapped_column(String(30), nullable=False)
    duration_days: Mapped[int] = mapped_column(Integer, nullable=False)
    instructions: Mapped[str | None] = mapped_column(Text, nullable=True)

    prescription: Mapped[Prescription] = relationship(back_populates="items")
    medicine: Mapped["MedicineCatalog"] = relationship()
