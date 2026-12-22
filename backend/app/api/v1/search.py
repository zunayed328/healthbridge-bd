from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import and_, case, func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.dependencies import get_current_user
from app.core.geo import haversine_km
from app.core.pharmacy_metrics import increment_pharmacy_metric
from app.models.design_batch2 import DemoDoctor
from app.models.medicine import MedicineCatalog
from app.models.pharmacy import Pharmacy
from app.models.user import User
from app.schemas.global_search import (
    GlobalSearchCounts,
    GlobalSearchDoctor,
    GlobalSearchMedicine,
    GlobalSearchPharmacy,
    GlobalSearchResponse,
)

router = APIRouter(prefix="/search", tags=["Search"])


@router.get("/global", response_model=GlobalSearchResponse)
async def global_search(
    q: str = Query(..., min_length=1, max_length=100),
    lat: float | None = Query(None, ge=-90, le=90),
    lng: float | None = Query(None, ge=-180, le=180),
    limit: int = Query(20, ge=1, le=50),
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> GlobalSearchResponse:
    del current_user
    query = q.strip()
    if not query:
        raise HTTPException(status_code=422, detail="Search query cannot be blank")
    if (lat is None) != (lng is None):
        raise HTTPException(
            status_code=422,
            detail="Both latitude and longitude are required",
        )
    pattern = f"%{query}%"

    doctor_filter = and_(
        DemoDoctor.is_listed.is_(True),
        or_(
            DemoDoctor.name.ilike(pattern),
            DemoDoctor.specialty.ilike(pattern),
            DemoDoctor.hospital.ilike(pattern),
        ),
    )
    medicine_filter = or_(
        MedicineCatalog.brand_name.ilike(pattern),
        MedicineCatalog.generic_name.ilike(pattern),
        MedicineCatalog.manufacturer.ilike(pattern),
    )
    pharmacy_filter = or_(
        Pharmacy.name.ilike(pattern),
        Pharmacy.area.ilike(pattern),
        Pharmacy.address.ilike(pattern),
    )

    doctor_count = await db.scalar(
        select(func.count()).select_from(DemoDoctor).where(doctor_filter)
    )
    medicine_count = await db.scalar(
        select(func.count())
        .select_from(MedicineCatalog)
        .where(MedicineCatalog.is_active.is_(True), medicine_filter)
    )
    pharmacy_count = await db.scalar(
        select(func.count())
        .select_from(Pharmacy)
        .where(Pharmacy.is_active.is_(True), pharmacy_filter)
    )

    doctor_rows = (
        await db.execute(
            select(DemoDoctor)
            .where(doctor_filter)
            .order_by(
                DemoDoctor.doctor_profile_id.is_(None), DemoDoctor.distance_km
            )
            .limit(limit)
        )
    ).scalars().all()
    medicine_rows = (
        await db.execute(
            select(MedicineCatalog)
            .where(MedicineCatalog.is_active.is_(True), medicine_filter)
            # A name that starts with the typed text comes first.
            .order_by(
                case((MedicineCatalog.brand_name.ilike(f"{query}%"), 0), else_=1),
                MedicineCatalog.brand_name,
            )
            .limit(limit)
        )
    ).scalars().all()
    pharmacy_rows = (
        await db.execute(
            select(Pharmacy)
            .where(Pharmacy.is_active.is_(True), pharmacy_filter)
            .order_by(Pharmacy.name)
            .limit(limit)
        )
    ).scalars().all()
    for pharmacy in pharmacy_rows:
        await increment_pharmacy_metric(db, pharmacy.id, "searches")
    if pharmacy_rows:
        await db.commit()

    doctors = []
    for doctor in doctor_rows:
        distance = (
            haversine_km(lat, lng, doctor.latitude, doctor.longitude)
            if lat is not None
            and lng is not None
            and doctor.latitude is not None
            and doctor.longitude is not None
            else None
        )
        doctors.append(
            GlobalSearchDoctor(
                id=doctor.id,
                name=doctor.name,
                specialty=doctor.specialty,
                hospital=doctor.hospital,
                experience_years=doctor.experience_years,
                rating=doctor.rating / 10 if doctor.rating else None,
                is_verified=getattr(doctor, "doctor_profile_id", None) is not None,
                fee=doctor.fee,
                available=doctor.available,
                latitude=doctor.latitude,
                longitude=doctor.longitude,
                distance_km=distance,
            )
        )

    pharmacies = []
    for pharmacy in pharmacy_rows:
        distance = (
            haversine_km(lat, lng, float(pharmacy.latitude), float(pharmacy.longitude))
            if lat is not None
            and lng is not None
            and pharmacy.latitude is not None
            and pharmacy.longitude is not None
            else None
        )
        pharmacies.append(
            GlobalSearchPharmacy(
                id=pharmacy.id,
                name=pharmacy.name,
                area=pharmacy.area,
                address=pharmacy.address,
                latitude=float(pharmacy.latitude) if pharmacy.latitude is not None else None,
                longitude=float(pharmacy.longitude) if pharmacy.longitude is not None else None,
                distance_km=distance,
            )
        )

    if lat is not None and lng is not None:
        registered = {
            row.id
            for row in doctor_rows
            if getattr(row, "doctor_profile_id", None) is not None
        }
        doctors.sort(
            key=lambda item: (
                item.id not in registered,
                item.distance_km
                if item.distance_km is not None
                else float("inf")
            )
        )
        pharmacies.sort(
            key=lambda item: (
                item.distance_km
                if item.distance_km is not None
                else float("inf")
            )
        )

    medicines = [
        GlobalSearchMedicine(
            id=medicine.id,
            brand_name=medicine.brand_name,
            generic_name=medicine.generic_name,
            manufacturer=medicine.manufacturer,
            strength=medicine.strength,
            dosage_form=medicine.dosage_form,
            mrp=float(medicine.mrp) if medicine.mrp is not None else None,
            indications=getattr(medicine, "indications", None),
            requires_prescription=medicine.requires_prescription,
        )
        for medicine in medicine_rows
    ]

    return GlobalSearchResponse(
        query=query,
        counts=GlobalSearchCounts(
            doctors=doctor_count or 0,
            medicines=medicine_count or 0,
            pharmacies=pharmacy_count or 0,
        ),
        doctors=doctors,
        medicines=medicines,
        pharmacies=pharmacies,
    )
