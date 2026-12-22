import uuid

from fastapi import APIRouter, Depends, HTTPException, Query
from geoalchemy2.functions import ST_DWithin, ST_Distance, ST_MakePoint, ST_SetSRID
from geoalchemy2.types import Geography
from sqlalchemy import cast, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import joinedload, selectinload

from app.api.v1.doctors import doctor_is_approved
from app.core.database import get_db
from app.core.dependencies import get_current_user
from app.models.clinical import (
    DoctorProfile,
    Prescription,
    PrescriptionItem,
)
from app.models.medicine import MedicineCatalog, PharmacyInventory
from app.models.pharmacy import Pharmacy
from app.models.user import Role, User
from app.schemas.clinical import PrescriptionCreate
from app.services.doctor_directory import notify_new_prescription

router = APIRouter(prefix="/prescriptions", tags=["E-prescriptions"])


def _prescription_payload(prescription: Prescription) -> dict:
    return {
        "id": str(prescription.id),
        "prescription_number": prescription.prescription_number,
        "doctor_name": prescription.doctor.user.full_name
        if getattr(prescription, "doctor", None)
        else None,
        "created_at": prescription.created_at.isoformat()
        if prescription.created_at
        else None,
        "diagnosis": getattr(prescription, "diagnosis", None),
        "advice": prescription.advice,
        "items": [
            {
                "medicine_id": str(item.medicine_id),
                "brand_name": item.medicine.brand_name,
                "generic_name": item.medicine.generic_name,
                "dosage_form": item.medicine.dosage_form,
                "dosage_schedule": item.dosage_schedule,
                "duration_days": item.duration_days,
                "instructions": item.instructions,
            }
            for item in prescription.items
        ],
        "notice": "Follow the prescribing clinician's instructions; this app does not diagnose.",
    }


@router.post("", status_code=201)
async def create_prescription(
    payload: PrescriptionCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    if not current_user.role or current_user.role.name != "doctor":
        raise HTTPException(status_code=403, detail="Doctor account required")
    profile = await db.scalar(
        select(DoctorProfile).where(DoctorProfile.user_id == current_user.id)
    )
    if profile is None:
        raise HTTPException(status_code=409, detail="Complete your doctor profile first")
    if not doctor_is_approved(profile):
        raise HTTPException(
            status_code=403,
            detail="Prescription issuing is disabled until admin review is approved",
        )
    patient = await db.scalar(
        select(User)
        .join(Role, User.role_id == Role.id)
        .where(User.id == payload.patient_id, Role.name == "patient")
    )
    if patient is None:
        raise HTTPException(status_code=404, detail="Patient account not found")

    medicine_ids = [item.medicine_id for item in payload.items]
    if len(set(medicine_ids)) != len(medicine_ids):
        raise HTTPException(status_code=422, detail="Each medicine can appear once")
    result = await db.execute(
        select(MedicineCatalog).where(
            MedicineCatalog.id.in_(medicine_ids),
            MedicineCatalog.is_active.is_(True),
        )
    )
    medicines = {medicine.id: medicine for medicine in result.scalars().all()}
    if set(medicines) != set(medicine_ids):
        raise HTTPException(status_code=422, detail="One or more medicines are unavailable")

    prescription = Prescription(
        prescription_number=f"HB-{uuid.uuid4().hex[:12].upper()}",
        doctor_profile_id=profile.id,
        patient_id=patient.id,
        advice=payload.advice,
    )
    prescription.items = [
        PrescriptionItem(
            medicine_id=item.medicine_id,
            dosage_schedule=item.dosage_schedule,
            duration_days=item.duration_days,
            instructions=item.instructions,
        )
        for item in payload.items
    ]
    prescription.doctor = profile
    profile.user = current_user
    for item in prescription.items:
        item.medicine = medicines[item.medicine_id]
    db.add(prescription)
    notify_new_prescription(db, patient.id, current_user.full_name)
    await db.commit()
    return _prescription_payload(prescription)


@router.get("/my")
async def get_my_prescriptions(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    if not current_user.role or current_user.role.name not in ("patient", "doctor"):
        raise HTTPException(status_code=403, detail="Patient or doctor account required")
    query = select(Prescription).options(
        selectinload(Prescription.items).joinedload(PrescriptionItem.medicine),
        joinedload(Prescription.doctor).joinedload(DoctorProfile.user),
    )
    if current_user.role.name == "patient":
        query = query.where(Prescription.patient_id == current_user.id)
    else:
        profile = await db.scalar(
            select(DoctorProfile).where(DoctorProfile.user_id == current_user.id)
        )
        if profile is None:
            return {"prescriptions": []}
        query = query.where(Prescription.doctor_profile_id == profile.id)
    query = query.order_by(Prescription.created_at.desc())
    prescriptions = (await db.execute(query)).scalars().unique().all()
    output = []
    for prescription in prescriptions:
        output.append(_prescription_payload(prescription))
    return {"prescriptions": output}


@router.get("/{prescription_id}/nearby-stock")
async def get_prescription_nearby_stock(
    prescription_id: uuid.UUID,
    lat: float = Query(ge=-90, le=90),
    lng: float = Query(ge=-180, le=180),
    radius_km: float = Query(default=10, gt=0, le=100),
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    if not current_user.role or current_user.role.name != "patient":
        raise HTTPException(status_code=403, detail="Patient account required")
    prescription = await db.scalar(
        select(Prescription)
        .options(selectinload(Prescription.items).joinedload(PrescriptionItem.medicine))
        .where(
            Prescription.id == prescription_id,
            Prescription.patient_id == current_user.id,
        )
    )
    if prescription is None:
        raise HTTPException(status_code=404, detail="Prescription not found")

    medicine_ids = [item.medicine_id for item in prescription.items]
    point = cast(
        ST_SetSRID(ST_MakePoint(lng, lat), 4326),
        Geography(srid=4326),
    )
    pharmacy_point = cast(Pharmacy.location, Geography(srid=4326))
    result = await db.execute(
        select(
            PharmacyInventory.medicine_id,
            Pharmacy.id,
            Pharmacy.name,
            Pharmacy.address,
            Pharmacy.phone,
            Pharmacy.latitude,
            Pharmacy.longitude,
            PharmacyInventory.stock_status,
            PharmacyInventory.quantity,
            PharmacyInventory.price,
            ST_Distance(pharmacy_point, point).label("distance_m"),
        )
        .join(Pharmacy, Pharmacy.id == PharmacyInventory.pharmacy_id)
        .where(
            PharmacyInventory.medicine_id.in_(medicine_ids),
            PharmacyInventory.stock_status == "in_stock",
            PharmacyInventory.quantity > 0,
            PharmacyInventory.is_available.is_(True),
            Pharmacy.is_active.is_(True),
            Pharmacy.location.is_not(None),
            ST_DWithin(pharmacy_point, point, radius_km * 1000),
        )
        .order_by(ST_Distance(pharmacy_point, point))
    )
    stocks_by_medicine: dict[uuid.UUID, list[dict]] = {
        medicine_id: [] for medicine_id in medicine_ids
    }
    for row in result.all():
        stocks_by_medicine[row.medicine_id].append(
            {
                "pharmacy_id": str(row.id),
                "pharmacy_name": row.name,
                "address": row.address,
                "phone": row.phone,
                "latitude": float(row.latitude) if row.latitude is not None else None,
                "longitude": float(row.longitude) if row.longitude is not None else None,
                "stock_status": row.stock_status,
                "quantity": row.quantity,
                "price": float(row.price) if row.price is not None else None,
                "distance_km": round(row.distance_m / 1000, 2),
            }
        )
    medicines = [
        {
            "medicine_id": str(item.medicine_id),
            "brand_name": item.medicine.brand_name,
            "generic_name": item.medicine.generic_name,
            "nearby_pharmacies": stocks_by_medicine[item.medicine_id],
        }
        for item in prescription.items
    ]
    return {
        "prescription_id": str(prescription.id),
        "radius_km": radius_km,
        "medicines": medicines,
        "data_label": "Availability is not a reservation; call the pharmacy to confirm stock.",
    }
