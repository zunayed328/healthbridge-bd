import uuid
from datetime import datetime
from typing import Optional

from geoalchemy2.functions import ST_DWithin, ST_Distance, ST_MakePoint, ST_SetSRID
from geoalchemy2.types import Geography
from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import case, cast, func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.dependencies import require_admin
from app.core.rate_limit import limit_by_ip, report_requests
from app.models.medicine import MedicineCatalog, PharmacyInventory
from app.models.pharmacy import Pharmacy
from app.models.suspicious_report import SuspiciousReport
from app.schemas.medicine import (
    AlternativePharmacyResponse,
    MedicineAlternativeResponse,
    MedicineAlternativesResponse,
    MedicineCreate,
    MedicineDetailResponse,
    MedicineResponse,
    MedicineSearchResponse,
)
from app.schemas.scanner import (
    MedicineBasicInfo,
    SCAN_STATUS_MAP,
    ScanResultResponse,
    ScanStatus,
    SuspiciousReportCreate,
    SuspiciousReportResponse,
)

router = APIRouter(prefix="/medicines", tags=["Medicines"])


def _catalog_data_label(medicines: list[MedicineCatalog]) -> str:
    sourced = [
        bool(
            getattr(medicine, "extra_data", None)
            and medicine.extra_data.get("source_dataset")
        )
        for medicine in medicines
    ]
    if sourced and all(sourced):
        return (
            "Assorted Medicine Dataset snapshot; "
            "source and licensing not independently verified"
        )
    if any(sourced):
        return "Catalog data; source varies"
    return "Sample data"


async def _search_medicines(
    q: str | None,
    limit: int,
    offset: int,
    db: AsyncSession = Depends(get_db),
):
    query = select(MedicineCatalog).where(MedicineCatalog.is_active.is_(True))
    if q is not None:
        search = f"%{q.strip()}%"
        query = query.where(
            or_(
                MedicineCatalog.brand_name.ilike(search),
                MedicineCatalog.generic_name.ilike(search),
                MedicineCatalog.manufacturer.ilike(search),
            )
        )
    count_result = await db.execute(
        select(func.count()).select_from(query.subquery())
    )
    total = count_result.scalar() or 0

    ordering = [
        MedicineCatalog.brand_name.asc(),
        MedicineCatalog.generic_name.asc(),
        MedicineCatalog.id.asc(),
    ]
    if q is not None:
        normalized_query = func.lower(q.strip())
        ordering.insert(
            0,
            case(
                (
                    func.lower(MedicineCatalog.brand_name) == normalized_query,
                    0,
                ),
                (
                    func.lower(MedicineCatalog.brand_name).like(
                        normalized_query.concat("%")
                    ),
                    1,
                ),
                else_=2,
            ),
        )

    result = await db.execute(
        query.order_by(
            *ordering,
        )
        .offset(offset)
        .limit(limit)
    )
    medicines = result.scalars().all()

    return MedicineSearchResponse(
        total=total,
        medicines=medicines,
        data_label=_catalog_data_label(medicines),
        limit=limit,
        offset=offset,
    )


@router.get("", response_model=MedicineSearchResponse)
async def get_medicines(
    q: Optional[str] = Query(None, min_length=1, description="Search query"),
    limit: int = Query(20, gt=0, le=100),
    offset: int = Query(0, ge=0),
    db: AsyncSession = Depends(get_db),
):
    return await _search_medicines(q, limit, offset, db)


@router.get("/search", response_model=MedicineSearchResponse)
async def search_medicines(
    q: str = Query(..., min_length=1, description="Search query"),
    limit: int = Query(20, gt=0, le=100),
    offset: int = Query(0, ge=0),
    db: AsyncSession = Depends(get_db),
):
    return await _search_medicines(q, limit, offset, db)


@router.get(
    "/{medicine_id}/alternatives",
    response_model=MedicineAlternativesResponse,
)
async def get_medicine_alternatives(
    medicine_id: uuid.UUID,
    lat: Optional[float] = Query(None, ge=-90, le=90),
    lng: Optional[float] = Query(None, ge=-180, le=180),
    radius_km: float = Query(10.0, gt=0),
    limit: int = Query(20, gt=0, le=100),
    offset: int = Query(0, ge=0),
    db: AsyncSession = Depends(get_db),
):
    if (lat is None) != (lng is None):
        raise HTTPException(
            status_code=422,
            detail="Both lat and lng must be provided together",
        )

    medicine = (
        await db.execute(
            select(MedicineCatalog).where(
                MedicineCatalog.id == medicine_id,
                MedicineCatalog.is_active.is_(True),
            )
        )
    ).scalar_one_or_none()
    if medicine is None:
        raise HTTPException(status_code=404, detail="Medicine not found")

    alternatives_query = None
    total = 0
    if medicine.dosage_form:
        alternatives_query = select(MedicineCatalog).where(
            MedicineCatalog.is_active.is_(True),
            MedicineCatalog.id != medicine.id,
            func.lower(MedicineCatalog.generic_name)
            == medicine.generic_name.lower(),
            func.lower(MedicineCatalog.dosage_form)
            == medicine.dosage_form.lower(),
        )
        count_result = await db.execute(
            select(func.count()).select_from(alternatives_query.subquery())
        )
        total = count_result.scalar() or 0
        alternative_medicines = (
            await db.execute(
                alternatives_query
                .order_by(
                    MedicineCatalog.mrp.asc().nulls_last(),
                    MedicineCatalog.brand_name.asc(),
                    MedicineCatalog.id.asc(),
                )
                .offset(offset)
                .limit(limit)
            )
        ).scalars().all()
    else:
        alternative_medicines = []

    pharmacy_by_medicine: dict[uuid.UUID, list[AlternativePharmacyResponse]] = {
        alternative.id: [] for alternative in alternative_medicines
    }

    if alternative_medicines and lat is not None and lng is not None:
        location = cast(
            ST_SetSRID(ST_MakePoint(lng, lat), 4326),
            Geography(srid=4326),
        )
        pharmacy_location = cast(Pharmacy.location, Geography(srid=4326))
        distance = ST_Distance(pharmacy_location, location) / 1000
        inventory_rows = (
            await db.execute(
                select(
                    PharmacyInventory,
                    Pharmacy,
                    distance.label("distance_km"),
                )
                .join(
                    Pharmacy,
                    PharmacyInventory.pharmacy_id == Pharmacy.id,
                )
                .where(
                    PharmacyInventory.medicine_id.in_(
                        pharmacy_by_medicine.keys()
                    ),
                    Pharmacy.is_active.is_(True),
                    ST_DWithin(
                        pharmacy_location,
                        location,
                        radius_km * 1000,
                    ),
                )
                .order_by(distance.asc())
            )
        ).all()

        for inventory, pharmacy, distance_km in inventory_rows:
            pharmacy_by_medicine[inventory.medicine_id].append(
                AlternativePharmacyResponse(
                    pharmacy_id=pharmacy.id,
                    pharmacy_name=pharmacy.name,
                    pharmacy_address=pharmacy.address,
                    phone=pharmacy.phone,
                    opening_hours=pharmacy.opening_hours,
                    stock_status=inventory.stock_status,
                    stock_status_label={
                        "in_stock": "In Stock",
                        "low_stock": "Low Stock",
                        "out_of_stock": "Out of Stock",
                    }.get(inventory.stock_status, "Status Unknown"),
                    quantity=inventory.quantity,
                    price_per_unit=(
                        float(
                            inventory.price_per_unit
                            if inventory.price_per_unit is not None
                            else inventory.price
                        )
                        if (
                            inventory.price_per_unit is not None
                            or inventory.price is not None
                        )
                        else None
                    ),
                    distance_km=(
                        round(float(distance_km), 3)
                        if distance_km is not None
                        else None
                    ),
                    latitude=(
                        float(pharmacy.latitude)
                        if pharmacy.latitude is not None
                        else None
                    ),
                    longitude=(
                        float(pharmacy.longitude)
                        if pharmacy.longitude is not None
                        else None
                    ),
                )
            )

    return MedicineAlternativesResponse(
        medicine_id=medicine.id,
        generic_name=medicine.generic_name,
        dosage_form=medicine.dosage_form,
        alternatives=[
            MedicineAlternativeResponse(
                **MedicineResponse.model_validate(alternative).model_dump(),
                pharmacy_availability=pharmacy_by_medicine[alternative.id],
            )
            for alternative in alternative_medicines
        ],
        total=total,
        limit=limit,
        offset=offset,
        data_label=_catalog_data_label([medicine]),
    )


@router.get("/{medicine_id}", response_model=MedicineDetailResponse)
async def get_medicine(
    medicine_id: uuid.UUID,
    db: AsyncSession = Depends(get_db),
    limit: int = Query(20, gt=0, le=100),
    offset: int = Query(0, ge=0),
):
    result = await db.execute(
        select(MedicineCatalog).where(
            MedicineCatalog.id == medicine_id,
            MedicineCatalog.is_active == True,
        )
    )
    medicine = result.scalar_one_or_none()
    if not medicine:
        raise HTTPException(status_code=404, detail="Medicine not found")

    alternatives = []
    alternatives_total = 0
    if medicine.dosage_form:
        alternatives_query = select(MedicineCatalog).where(
            MedicineCatalog.is_active.is_(True),
            MedicineCatalog.id != medicine.id,
            func.lower(MedicineCatalog.generic_name)
            == medicine.generic_name.lower(),
            func.lower(MedicineCatalog.dosage_form)
            == medicine.dosage_form.lower(),
        )
        count_result = await db.execute(
            select(func.count()).select_from(alternatives_query.subquery())
        )
        alternatives_total = count_result.scalar() or 0
        alternatives = (
            await db.execute(
                alternatives_query
                .order_by(
                    MedicineCatalog.mrp.asc().nulls_last(),
                    MedicineCatalog.brand_name.asc(),
                    MedicineCatalog.id.asc(),
                )
                .offset(offset)
                .limit(limit)
            )
        ).scalars().all()
    return MedicineDetailResponse(
        **MedicineResponse.model_validate(medicine).model_dump(),
        alternatives=[
            MedicineResponse.model_validate(alternative)
            for alternative in alternatives
        ],
        alternatives_total=alternatives_total,
        alternatives_limit=limit,
        alternatives_offset=offset,
    )


@router.get("/barcode/{barcode}", response_model=ScanResultResponse)
async def scan_medicine_barcode(
    barcode: str,
    scanned_price: Optional[float] = None,
    db: AsyncSession = Depends(get_db),
):
    """
    Evidence-Aware Medicine Scanner.
    Returns honest risk assessment. Never claims lab confirmation.
    Checks: catalog match, suspicious reports, price mismatch.
    """
    scan_id = str(uuid.uuid4())
    scanned_at = datetime.utcnow()

    disclaimer = (
        "This is a risk assessment only, not lab confirmation. "
        "For suspicious medicines, consult a pharmacist or relevant regulator. "
        "এটি শুধুমাত্র ঝুঁকি মূল্যায়ন — ল্যাব নিশ্চিতকরণ নয়।"
    )

    risk_signals = []
    trust_indicators = []

    result = await db.execute(
        select(MedicineCatalog).where(
            MedicineCatalog.barcode == barcode
        )
    )
    medicine = result.scalar_one_or_none()

    report_count_result = await db.execute(
        select(func.count(SuspiciousReport.id)).where(
            SuspiciousReport.barcode == barcode
        )
    )
    suspicious_report_count = report_count_result.scalar() or 0

    confirmed_report_result = await db.execute(
        select(func.count(SuspiciousReport.id)).where(
            SuspiciousReport.barcode == barcode,
            SuspiciousReport.is_confirmed_suspicious == True,
        )
    )
    confirmed_suspicious_count = confirmed_report_result.scalar() or 0

    if medicine is None:
        if suspicious_report_count > 0:
            risk_signals.append(
                f"Not in medicine catalog — {suspicious_report_count} "
                "community report(s) filed"
            )
            status_info = SCAN_STATUS_MAP[ScanStatus.SUSPICIOUS]
        else:
            risk_signals.append("Barcode not found in medicine database")
            status_info = SCAN_STATUS_MAP[ScanStatus.UNVERIFIED]

        return ScanResultResponse(
            status=status_info.status,
            status_label=f"{status_info.icon} {status_info.label}",
            status_color=status_info.color,
            status_icon=status_info.icon,
            medicine=None,
            risk_signals=risk_signals,
            trust_indicators=trust_indicators,
            suspicious_report_count=suspicious_report_count,
            disclaimer=disclaimer,
            scan_id=scan_id,
            barcode_scanned=barcode,
            scanned_at=scanned_at,
        )

    trust_indicators.append("Found in medicine catalog")

    if confirmed_suspicious_count > 0:
        risk_signals.append(
            f"{confirmed_suspicious_count} confirmed suspicious "
            "report(s) for this barcode"
        )
        status = ScanStatus.PREVIOUSLY_REPORTED
    elif suspicious_report_count > 0:
        risk_signals.append(
            f"{suspicious_report_count} unconfirmed community "
            "report(s) — under review"
        )
        status = ScanStatus.CATALOG_MATCH_UNVERIFIED
    else:
        status = ScanStatus.CATALOG_MATCH
        trust_indicators.append("No suspicious reports on record")

    if scanned_price is not None and medicine.mrp is not None:
        price_diff_percent = (
            abs(scanned_price - float(medicine.mrp))
            / float(medicine.mrp)
            * 100
        )
        if price_diff_percent > 20:
            risk_signals.append(
                f"Price mismatch: scanned {scanned_price:.2f} vs "
                f"catalog MRP {float(medicine.mrp):.2f} "
                f"({price_diff_percent:.0f}% difference)"
            )
            if status == ScanStatus.CATALOG_MATCH:
                status = ScanStatus.PRICE_MISMATCH
        else:
            trust_indicators.append(
                f"Price within expected range "
                f"(MRP: {float(medicine.mrp):.2f})"
            )
    elif medicine.mrp is not None:
        trust_indicators.append(f"Catalog MRP: {float(medicine.mrp):.2f}")

    status_info = SCAN_STATUS_MAP[status]
    medicine_info = MedicineBasicInfo(
        id=medicine.id,
        brand_name=medicine.brand_name,
        generic_name=medicine.generic_name,
        manufacturer=medicine.manufacturer,
        strength=medicine.strength,
        dosage_form=medicine.dosage_form,
        price_mrp=float(medicine.mrp) if medicine.mrp is not None else None,
        barcode=medicine.barcode,
    )

    return ScanResultResponse(
        status=status_info.status,
        status_label=f"{status_info.icon} {status_info.label}",
        status_color=status_info.color,
        status_icon=status_info.icon,
        medicine=medicine_info,
        risk_signals=risk_signals,
        trust_indicators=trust_indicators,
        suspicious_report_count=suspicious_report_count,
        disclaimer=disclaimer,
        scan_id=scan_id,
        barcode_scanned=barcode,
        scanned_at=scanned_at,
    )


@router.post(
    "/report-suspicious",
    response_model=SuspiciousReportResponse,
    dependencies=[Depends(limit_by_ip(report_requests))],
)
async def report_suspicious_medicine(
    report: SuspiciousReportCreate,
    db: AsyncSession = Depends(get_db),
):
    """
    Report a suspicious medicine package.
    Community reports become risk signals in future scans.
    Anonymous reporting is allowed by default.
    """
    valid_reasons = [
        "price_mismatch",
        "packaging_issue",
        "wrong_smell_color",
        "suspected_fake",
        "batch_mismatch",
        "other",
    ]

    if report.report_reason not in valid_reasons:
        raise HTTPException(
            status_code=422,
            detail=(
                "Invalid report_reason. Must be one of: "
                f"{', '.join(valid_reasons)}"
            ),
        )

    new_report = SuspiciousReport(
        barcode=report.barcode,
        medicine_name=report.medicine_name,
        report_reason=report.report_reason,
        description=report.description,
        pharmacy_name=report.pharmacy_name,
        location_area=report.location_area,
        is_anonymous=report.is_anonymous,
        is_reviewed=False,
        is_confirmed_suspicious=False,
    )
    db.add(new_report)
    await db.commit()
    await db.refresh(new_report)

    return SuspiciousReportResponse(
        id=str(new_report.id),
        barcode=new_report.barcode,
        report_reason=new_report.report_reason,
        is_anonymous=new_report.is_anonymous,
        created_at=new_report.created_at,
        message=(
            "Thank you for your report. Our team will review it. "
            "This barcode will now show a community report warning "
            "during scans. আপনার রিপোর্টের জন্য ধন্যবাদ।"
        ),
    )


@router.post(
    "/",
    response_model=MedicineResponse,
    status_code=201,
    dependencies=[Depends(require_admin)],
)
async def create_medicine(
    medicine_data: MedicineCreate,
    db: AsyncSession = Depends(get_db),
):
    medicine = MedicineCatalog(
        id=uuid.uuid4(),
        **medicine_data.model_dump(),
        is_active=True,
    )
    db.add(medicine)
    await db.commit()
    await db.refresh(medicine)
    return medicine
