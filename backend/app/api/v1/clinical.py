import uuid

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import or_, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import joinedload, selectinload

from app.api.v1.doctors import ensure_default_doctor_profile
from app.core.database import get_db
from app.core.dependencies import get_current_user
from app.models.clinical import (
    DoctorAppointment,
    DoctorProfile,
    Prescription,
    PrescriptionItem,
)
from app.models.medicine import MedicineCatalog
from app.models.user import Role, User
from app.schemas.clinical import ClinicalPrescriptionCreate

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
    doctor_user: User,
) -> tuple[User, str | None, str | None]:
    if payload.patient_id is not None:
        user = await db.get(User, payload.patient_id)
        if user is not None:
            return user, payload.patient_name or user.full_name, user.email

    if payload.patient_email:
        email = payload.patient_email.strip().lower()
        user = await db.scalar(select(User).where(User.email == email))
        if user is not None:
            return user, payload.patient_name or user.full_name, user.email

    if payload.appointment_id is not None:
        appt = await db.get(DoctorAppointment, payload.appointment_id)
        if appt is not None and appt.patient_id is not None:
            user = await db.get(User, appt.patient_id)
            if user is not None:
                return user, payload.patient_name or appt.patient_name, appt.patient_email

    fallback_patient = await db.scalar(
        select(User)
        .join(Role, User.role_id == Role.id)
        .where(Role.name == "patient")
        .order_by(User.created_at.asc())
        .limit(1)
    )
    if fallback_patient is not None:
        return (
            fallback_patient,
            payload.patient_name or fallback_patient.full_name,
            payload.patient_email or fallback_patient.email,
        )
    return (
        doctor_user,
        payload.patient_name or "Walk-in Patient",
        payload.patient_email,
    )


async def _resolve_medicine(
    db: AsyncSession,
    medicine_id: uuid.UUID | None,
    medicine_name: str | None,
) -> MedicineCatalog:
    if medicine_id is not None:
        med = await db.get(MedicineCatalog, medicine_id)
        if med is not None:
            return med

    if medicine_name and medicine_name.strip():
        q = medicine_name.strip()
        med = await db.scalar(
            select(MedicineCatalog)
            .where(
                MedicineCatalog.is_active.is_(True),
                or_(
                    MedicineCatalog.brand_name.ilike(f"%{q}%"),
                    MedicineCatalog.generic_name.ilike(f"%{q}%"),
                ),
            )
            .limit(1)
        )
        if med is not None:
            return med

    fallback = await db.scalar(
        select(MedicineCatalog).where(MedicineCatalog.is_active.is_(True)).limit(1)
    )
    if fallback is None:
        raise HTTPException(
            status_code=422,
            detail="Medicine catalog is empty; seed medicines first",
        )
    return fallback


@router.post("/prescriptions", status_code=201)
async def issue_clinical_prescription(
    payload: ClinicalPrescriptionCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    _require_doctor(current_user)
    profile = await ensure_default_doctor_profile(db, current_user)
    patient_user, resolved_name, resolved_email = await _resolve_patient(
        db, payload, current_user
    )

    items: list[PrescriptionItem] = []
    seen_meds: set[uuid.UUID] = set()
    medicines_by_id: dict[uuid.UUID, MedicineCatalog] = {}
    for item_in in payload.items:
        medicine = await _resolve_medicine(
            db, item_in.medicine_id, item_in.medicine_name
        )
        if medicine.id in seen_meds:
            continue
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

    if payload.appointment_id is not None:
        appt = await db.scalar(
            select(DoctorAppointment).where(
                DoctorAppointment.id == payload.appointment_id,
                DoctorAppointment.doctor_profile_id == profile.id,
            )
        )
        if appt is not None:
            appt.status = "completed"

    await db.commit()
    return _clinical_prescription_payload(
        prescription,
        patient_name=resolved_name,
        patient_email=resolved_email,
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
