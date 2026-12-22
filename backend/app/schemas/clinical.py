import uuid
from typing import Annotated

from pydantic import BaseModel, Field, field_validator


ShortText = Annotated[str, Field(min_length=1, max_length=255)]


def _check_dosage_schedule(value: str) -> str:
    doses = [int(item) for item in value.split("+")]
    if any(dose > 5 for dose in doses) or sum(doses) > 10:
        raise ValueError("Each dose must be 0-5 and total daily doses at most 10")
    if not any(doses):
        raise ValueError("At least one dose must be scheduled")
    return value


class DoctorProfileCreate(BaseModel):
    bmdc_registration_number: ShortText
    specialty: ShortText
    qualifications: Annotated[str, Field(min_length=1, max_length=2000)]
    chamber_address: Annotated[str, Field(min_length=1, max_length=2000)]
    consultation_fee: int = Field(ge=0, le=100000)
    experience_years: int = Field(default=8, ge=0, le=80)
    available_time_slots: list[ShortText] = Field(default_factory=list, max_length=100)
    latitude: float | None = Field(default=None, ge=-90, le=90)
    longitude: float | None = Field(default=None, ge=-180, le=180)


class DoctorProfileUpdate(BaseModel):
    bmdc_registration_number: ShortText | None = None
    specialty: ShortText | None = None
    qualifications: Annotated[str, Field(min_length=1, max_length=2000)] | None = None
    chamber_address: Annotated[str, Field(min_length=1, max_length=2000)] | None = None
    consultation_fee: int | None = Field(default=None, ge=0, le=100000)
    experience_years: int | None = Field(default=None, ge=0, le=80)
    available_time_slots: list[ShortText] | None = Field(default=None, max_length=100)
    latitude: float | None = Field(default=None, ge=-90, le=90)
    longitude: float | None = Field(default=None, ge=-180, le=180)


class DoctorAppointmentStatusUpdate(BaseModel):
    status: str = Field(pattern=r"^(pending|confirmed|completed|cancelled)$")


class PrescriptionItemCreate(BaseModel):
    medicine_id: uuid.UUID
    dosage_schedule: Annotated[
        str, Field(pattern=r"^\d+\+\d+\+\d+$", max_length=30)
    ]
    duration_days: int = Field(ge=1, le=365)
    instructions: Annotated[str, Field(max_length=1000)] | None = None

    @field_validator("dosage_schedule")
    @classmethod
    def validate_dosage_schedule(cls, value: str) -> str:
        return _check_dosage_schedule(value)


class PrescriptionCreate(BaseModel):
    patient_id: uuid.UUID
    advice: Annotated[str, Field(max_length=2000)] | None = None
    items: list[PrescriptionItemCreate] = Field(min_length=1, max_length=30)


class ClinicalPrescriptionItemCreate(BaseModel):
    medicine_id: uuid.UUID | None = None
    medicine_name: Annotated[str, Field(max_length=255)] | None = None
    dosage_schedule: Annotated[
        str, Field(pattern=r"^\d+\+\d+\+\d+$", max_length=30)
    ] = "1+0+1"
    duration_days: int = Field(default=5, ge=1, le=365)
    meal_timing: Annotated[str, Field(max_length=120)] | None = None
    instructions: Annotated[str, Field(max_length=1000)] | None = None

    @field_validator("dosage_schedule")
    @classmethod
    def validate_dosage_schedule(cls, value: str) -> str:
        return _check_dosage_schedule(value)


class ClinicalPrescriptionCreate(BaseModel):
    patient_id: uuid.UUID | None = None
    patient_email: Annotated[str, Field(max_length=255)] | None = None
    patient_name: Annotated[str, Field(max_length=255)] | None = None
    appointment_id: uuid.UUID | None = None
    diagnosis: Annotated[str, Field(max_length=1000)] | None = None
    advice: Annotated[str, Field(max_length=2000)] | None = None
    items: list[ClinicalPrescriptionItemCreate] = Field(min_length=1, max_length=30)


class DoctorProfileReview(BaseModel):
    verification_status: str = Field(
        pattern=r"^(admin_approved|rejected)$"
    )
    # "Bengali / English" for a ready-made reason, plain text for a typed one.
    reason: str | None = Field(default=None, max_length=300)


class NearbyPrescriptionStockResponse(BaseModel):
    prescription_id: uuid.UUID
    medicines: list[dict]
    radius_km: float
    data_label: str = "Stock availability can change; confirm with the pharmacy."
