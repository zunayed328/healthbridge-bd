import uuid

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import joinedload, selectinload

from app.api.v1.doctors import doctor_is_approved, ensure_default_doctor_profile
from app.core.database import get_db
from app.core.dependencies import get_current_user
from app.models.clinical import (
    DoctorAppointment,
    DoctorProfile,
    Prescription,
    PrescriptionItem,
)
from app.models.medicine import MedicineCatalog
from app.models.user import User
from app.schemas.clinical import ClinicalPrescriptionCreate
from app.services.doctor_directory import (
    notify_new_prescription,
    update_patient_booking,
)

router = APIRouter(prefix="/clinical", tags=["Clinical workspace"])


def _require_doctor(user: User) -> None:
    if not user.role or user.role.name != "doctor":
        raise HTTPException(status_code=403, detail="Doctor account required")


def _clinical_prescription_payload(
    prescription: Prescription,
    patient_name: str | None = None,
    patient_email: str | None = None,
    doctor_name: str | None = None,
    medicines_by_id: dict[uuid.UUID, MedicineCatalog] | None = None,
) -> dict:
    patient_obj = getattr(prescription, "patient", None)
    doctor_obj = getattr(prescription, "doctor", None)
    resolved_name = (
        patient_name
        or getattr(patient_obj, "full_name", None)
        or getattr(patient_obj, "email", None)
        or "Patient"
    )
    resolved_email = patient_email or getattr(patient_obj, "email", None)
    resolved_doctor = doctor_name or (
        getattr(getattr(doctor_obj, "user", None), "full_name", None)
        if doctor_obj is not None
        else None
    )
    med_lookup = medicines_by_id or {}
    return {
        "id": str(prescription.id),
        "prescription_number": prescription.prescription_number,
        "patient_id": str(prescription.patient_id),
        "patient_name": resolved_name,
        "patient_email": resolved_email,
        "doctor_name": resolved_doctor,
        "diagnosis": getattr(prescription, "diagnosis", None),
        "advice": prescription.advice,
        "created_at": (
            prescription.created_at.isoformat() if prescription.created_at else None
        ),
        "items": [
            {
                "medicine_id": str(item.medicine_id),
                "brand_name": (
                    med_lookup[item.medicine_id].brand_name
                    if item.medicine_id in med_lookup
                    else (item.medicine.brand_name if getattr(item, "medicine", None) else "Medicine")
                ),
                "generic_name": (
                    med_lookup[item.medicine_id].generic_name
                    if item.medicine_id in med_lookup
                    else (item.medicine.generic_name if getattr(item, "medicine", None) else "")
                ),
                "dosage_form": (
                    med_lookup[item.medicine_id].dosage_form
                    if item.medicine_id in med_lookup
                    else (item.medicine.dosage_form if getattr(item, "medicine", None) else None)
                ),
                "dosage_schedule": item.dosage_schedule,
                "duration_days": item.duration_days,
                "instructions": item.instructions,
            }
            for item in prescription.items
        ],
        "notice": "Follow the prescribing clinician's instructions; this app does not diagnose.",
    }


async def _resolve_patient(
    db: AsyncSession,
    payload: ClinicalPrescriptionCreate,
    appointment: DoctorAppointment | None,
) -> User:
    """Find exactly the patient the doctor named; never guess another account."""
    if payload.patient_id is not None:
        user = await db.get(User, payload.patient_id, options=[joinedload(User.role)])
    elif payload.patient_email and payload.patient_email.strip():
        user = await db.scalar(
            select(User)
            .options(joinedload(User.role))
            .where(User.email == payload.patient_email.strip().lower())
        )
    elif appointment is not None and appointment.patient_id is not None:
        user = await db.get(
            User, appointment.patient_id, options=[joinedload(User.role)]
        )
    else:
        raise HTTPException(
            status_code=422,
            detail=(
                "রোগীর নিবন্ধিত ইমেইল দিন / "
                "Enter the registered email of the patient"
            ),
        )

    if (
        user is None
        or not user.is_active
        or user.role is None
        or user.role.name != "patient"
    ):
        raise HTTPException(
            status_code=404,
            detail=(
                "রোগীর অ্যাকাউন্ট পাওয়া যায়নি / "
                "No active patient account matches; prescription not saved"
            ),
        )
    typed_email = (payload.patient_email or "").strip().lower()
    if typed_email and typed_email != user.email.lower():
        raise HTTPException(
            status_code=422,
            detail="The patient ID and email belong to different accounts",
        )
    if (
        appointment is not None
        and appointment.patient_id is not None
        and appointment.patient_id != user.id
    ):
        raise HTTPException(
            status_code=422,
            detail="The selected patient does not match this appointment",
        )
    return user


async def _resolve_medicine(
    db: AsyncSession,
    medicine_id: uuid.UUID | None,
    medicine_name: str | None,
) -> MedicineCatalog:
    """Resolve the exact medicine requested; never substitute another one."""
    if medicine_id is not None:
        medicine = await db.get(MedicineCatalog, medicine_id)
        if medicine is None or not medicine.is_active:
            raise HTTPException(
                status_code=422,
                detail="A selected medicine is unavailable; choose it again",
            )
        return medicine

    name = (medicine_name or "").strip()
    if not name:
        raise HTTPException(
            status_code=422, detail="Choose a medicine from the catalog"
        )
    matches = (
        await db.scalars(
            select(MedicineCatalog)
            .where(
                MedicineCatalog.is_active.is_(True),
                func.lower(MedicineCatalog.brand_name) == name.lower(),
            )
            .limit(2)
        )
    ).all()
    if len(matches) != 1:
        raise HTTPException(
            status_code=422,
            detail=(
                f"'{name}' does not identify exactly one catalog medicine; "
                "choose it from the search results"
            ),
        )
    return matches[0]


@router.post("/prescriptions", status_code=201)
async def issue_clinical_prescription(
    payload: ClinicalPrescriptionCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    _require_doctor(current_user)
    profile = await ensure_default_doctor_profile(db, current_user)
    if not doctor_is_approved(profile):
        raise HTTPException(
            status_code=403,
            detail=(
                "অ্যাডমিন অনুমোদনের আগে প্রেসক্রিপশন দেওয়া যাবে না / "
                "Prescription issuing is disabled until admin review is approved"
            ),
        )

    appointment = None
    if payload.appointment_id is not None:
        appointment = await db.scalar(
            select(DoctorAppointment).where(
                DoctorAppointment.id == payload.appointment_id,
                DoctorAppointment.doctor_profile_id == profile.id,
            )
        )
        if appointment is None:
            raise HTTPException(status_code=404, detail="Appointment not found")
    patient_user = await _resolve_patient(db, payload, appointment)

    items: list[PrescriptionItem] = []
    seen_meds: set[uuid.UUID] = set()
    medicines_by_id: dict[uuid.UUID, MedicineCatalog] = {}
    for item_in in payload.items:
        medicine = await _resolve_medicine(
            db, item_in.medicine_id, item_in.medicine_name
        )
        if medicine.id in seen_meds:
            raise HTTPException(
                status_code=422, detail="Each medicine can appear once"
            )
        seen_meds.add(medicine.id)
        medicines_by_id[medicine.id] = medicine
        notes_parts = [
            part.strip()
            for part in (item_in.meal_timing, item_in.instructions)
            if part and part.strip()
        ]
        rx_item = PrescriptionItem(
            medicine_id=medicine.id,
            dosage_schedule=item_in.dosage_schedule,
            duration_days=item_in.duration_days,
            instructions=" · ".join(notes_parts) if notes_parts else None,
        )
        items.append(rx_item)

    prescription = Prescription(
        id=uuid.uuid4(),
        prescription_number=f"HB-{uuid.uuid4().hex[:10].upper()}",
        doctor_profile_id=profile.id,
        patient_id=patient_user.id,
        diagnosis=payload.diagnosis.strip() if payload.diagnosis else None,
        advice=payload.advice.strip() if payload.advice else None,
    )
    prescription.items = items
    db.add(prescription)

    if appointment is not None:
        appointment.status = "completed"
        # The patient's own booking must not stay open.
        await update_patient_booking(db, appointment)
    notify_new_prescription(db, patient_user.id, current_user.full_name)

    await db.commit()
    return _clinical_prescription_payload(
        prescription,
        patient_name=patient_user.full_name,
        patient_email=patient_user.email,
        doctor_name=current_user.full_name,
        medicines_by_id=medicines_by_id,
    )


@router.get("/doctor/prescriptions")
async def list_doctor_prescriptions(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    _require_doctor(current_user)
    profile = await ensure_default_doctor_profile(db, current_user)
    rows = (
        await db.execute(
            select(Prescription)
            .options(
                selectinload(Prescription.items).joinedload(PrescriptionItem.medicine),
                joinedload(Prescription.doctor).joinedload(DoctorProfile.user),
                joinedload(Prescription.patient),
            )
            .where(Prescription.doctor_profile_id == profile.id)
            .order_by(Prescription.created_at.desc())
        )
    ).scalars().unique().all()
    prescriptions = [_clinical_prescription_payload(row) for row in rows]
    return {
        "total": len(prescriptions),
        "prescriptions": prescriptions,
    }
