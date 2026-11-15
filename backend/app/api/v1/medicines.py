import uuid
from datetime import datetime
from typing import Optional
from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import func, or_, select
from app.core.database import get_db
from app.models.medicine import MedicineCatalog
from app.models.suspicious_report import SuspiciousReport
from app.schemas.medicine import (
    MedicineCreate,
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


@router.get("/search", response_model=MedicineSearchResponse)
async def search_medicines(
    q: str = Query(..., min_length=1, description="Search query"),
    limit: int = Query(20, le=100),
    offset: int = Query(0, ge=0),
    db: AsyncSession = Depends(get_db),
):
    search = f"%{q}%"
    query = select(MedicineCatalog).where(
        MedicineCatalog.is_active == True,
        or_(
            MedicineCatalog.brand_name.ilike(search),
            MedicineCatalog.generic_name.ilike(search),
            MedicineCatalog.manufacturer.ilike(search),
        ),
    )
    count_result = await db.execute(
        select(func.count()).select_from(query.subquery())
    )
    total = count_result.scalar()

    result = await db.execute(query.offset(offset).limit(limit))
    medicines = result.scalars().all()

    return MedicineSearchResponse(
        total=total,
        medicines=medicines,
        data_label="Sample data",
    )


@router.get("/{medicine_id}", response_model=MedicineResponse)
async def get_medicine(
    medicine_id: uuid.UUID,
    db: AsyncSession = Depends(get_db),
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
    return medicine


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


@router.post("/", response_model=MedicineResponse, status_code=201)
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
