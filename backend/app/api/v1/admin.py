"""
Admin and DGDA Trust Intelligence API Router.
"""

import json
import uuid
from datetime import datetime
from pathlib import Path
from typing import List, Optional
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel
from sqlalchemy import and_, case, func, or_, select, update
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import contains_eager, joinedload

from app.core.database import get_db
from app.core.dependencies import require_admin
from app.models.audit import AuditEvent
from app.models.clinical import DoctorProfile
from app.models.medicine import MedicineCatalog
from app.models.pharmacy import Pharmacy
from app.models.suspicious_report import SuspiciousReport
from app.models.design_batch2 import BloodRequest, SosAlert
from app.models.user import Role, User
from app.schemas.clinical import DoctorProfileReview
from app.services.doctor_directory import (
    LEGACY_PLACEHOLDER_BMDC,
    REJECTED_TITLE,
    UNSET_BMDC_PREFIX,
    has_real_registration_number,
    notify,
    rejection_message,
    set_doctor_listed,
    sync_doctor_listing,
)
from app.services.sos_community import (
    ACTIVE_STATUSES,
    admin_payload,
    resolve,
    role_of,
)

router = APIRouter(
    prefix="/admin",
    tags=["Admin Trust Intelligence"],
    dependencies=[Depends(require_admin)],
)


@router.patch("/doctors/{doctor_profile_id}/review")
async def review_doctor_profile(
    doctor_profile_id: str,
    payload: DoctorProfileReview,
    db: AsyncSession = Depends(get_db),
):
    try:
        profile_uuid = uuid.UUID(doctor_profile_id)
    except ValueError as error:
        raise HTTPException(status_code=422, detail="Invalid doctor profile ID") from error
    profile = await db.get(
        DoctorProfile, profile_uuid, options=[joinedload(DoctorProfile.user)]
    )
    if profile is None:
        raise HTTPException(status_code=404, detail="Doctor profile not found")
    if (
        payload.verification_status == "admin_approved"
        and not has_real_registration_number(profile)
    ):
        raise HTTPException(
            status_code=409,
            detail="The doctor has not entered a registration number yet",
        )
    profile.verification_status = payload.verification_status
    # The same transaction puts the doctor on the patients' list, or hides them.
    await sync_doctor_listing(
        db, profile, profile.user.full_name if profile.user else None
    )
    if profile.user and not getattr(profile.user, "is_active", True):
        # Approving a suspended doctor must not show them to patients yet.
        await set_doctor_listed(db, profile.user, listed=False)
    approved = payload.verification_status == "admin_approved"
    notify(
        db,
        profile.user_id,
        "প্রোফাইল অনুমোদিত / Profile approved"
        if approved
        else REJECTED_TITLE,
        "রোগীরা এখন আপনাকে খুঁজে বুক করতে পারবেন। / "
        "Patients can now find and book you."
        if approved
        else rejection_message(payload.reason),
        "account",
    )
    await db.commit()
    return {
        "id": str(profile.id),
        "verification_status": profile.verification_status,
        "notice": (
            "This is an internal admin review status; it is not an official "
            "BMDC verification claim."
        ),
    }


@router.get("/doctors")
async def list_doctor_profiles(
    verification_status: str | None = Query(
        default="pending_admin_review",
        pattern="^(pending_admin_review|admin_approved|rejected)$",
    ),
    limit: int = Query(50, ge=1, le=100),
    db: AsyncSession = Depends(get_db),
):
    number = DoctorProfile.bmdc_registration_number
    has_number = and_(
        ~number.startswith(UNSET_BMDC_PREFIX, autoescape=True),
        ~number.startswith(LEGACY_PLACEHOLDER_BMDC, autoescape=True),
    )
    query = (
        select(DoctorProfile)
        .join(DoctorProfile.user)
        .options(contains_eager(DoctorProfile.user))
        .where(User.is_active.is_(True))
    )
    if verification_status == "pending_admin_review":
        # An old automatic approval without a real number still needs a review.
        query = query.where(
            or_(
                DoctorProfile.verification_status == verification_status,
                and_(
                    DoctorProfile.verification_status == "admin_approved",
                    ~has_number,
                ),
            )
        )
    elif verification_status == "admin_approved":
        query = query.where(
            DoctorProfile.verification_status == verification_status, has_number
        )
    elif verification_status is not None:
        query = query.where(
            DoctorProfile.verification_status == verification_status
        )
    profiles = (
        await db.execute(
            # Ready to decide first, then the newest registrations.
            query.order_by(
                case((has_number, 0), else_=1), DoctorProfile.created_at.desc()
            ).limit(limit)
        )
    ).scalars().unique().all()
    return {
        "profiles": [
            {
                "id": str(profile.id),
                "name": profile.user.full_name,
                "email": profile.user.email,
                "bmdc_registration_number": (
                    profile.bmdc_registration_number
                    if has_real_registration_number(profile)
                    else ""
                ),
                "specialty": profile.specialty,
                "qualifications": profile.qualifications,
                "chamber_address": profile.chamber_address,
                "consultation_fee": profile.consultation_fee,
                "experience_years": profile.experience_years,
                "registered_at": (
                    profile.created_at.isoformat() if profile.created_at else None
                ),
                "available_time_slots": profile.available_time_slots,
                "verification_status": profile.verification_status,
                "notice": (
                    "Self-reported registration details; review status is not "
                    "an official BMDC verification."
                ),
            }
            for profile in profiles
        ]
    }


_DELETED_EMAIL = "%@deleted.invalid"
_ROLE_GROUPS = {
    "patient": ("patient",),
    "doctor": ("doctor",),
    "pharmacy": ("pharmacy", "pharmacy_owner"),
    "admin": ("admin",),
}


class AccountStatusUpdate(BaseModel):
    is_active: bool


def _account_payload(user: User) -> dict:
    """Account facts only: never health data, messages or credentials."""
    return {
        "id": str(user.id),
        "name": user.full_name,
        "email": user.email,
        "role": role_of(user),
        "is_active": user.is_active,
        "joined_at": user.created_at.isoformat() if user.created_at else None,
        "last_login_at": (
            user.last_login_at.isoformat() if user.last_login_at else None
        ),
        # Admins cannot lock each other, or themselves, out.
        "can_change_status": role_of(user) != "admin",
    }


@router.get("/users")
async def list_accounts(
    role: str | None = Query(None, pattern="^(patient|doctor|pharmacy|admin)$"),
    q: str | None = Query(None, max_length=100),
    limit: int = Query(50, ge=1, le=100),
    offset: int = Query(0, ge=0),
    db: AsyncSession = Depends(get_db),
):
    filters = [User.email.not_like(_DELETED_EMAIL)]
    if role is not None:
        filters.append(Role.name.in_(_ROLE_GROUPS[role]))
    text = (q or "").strip()
    if text:
        filters.append(
            or_(
                User.full_name.icontains(text, autoescape=True),
                User.email.icontains(text, autoescape=True),
            )
        )
    total = await db.scalar(
        select(func.count(User.id)).join(User.role).where(*filters)
    )
    users = (
        await db.execute(
            select(User)
            .join(User.role)
            .options(contains_eager(User.role))
            .where(*filters)
            .order_by(User.created_at.desc(), User.id)
            .limit(limit)
            .offset(offset)
        )
    ).scalars().unique().all()
    return {
        "total": total or 0,
        "users": [_account_payload(user) for user in users],
    }


@router.patch("/users/{user_id}/status")
async def change_account_status(
    user_id: UUID,
    payload: AccountStatusUpdate,
    db: AsyncSession = Depends(get_db),
    admin_user: User = Depends(require_admin),
):
    user = await db.scalar(
        select(User).options(joinedload(User.role)).where(User.id == user_id)
    )
    if user is None or user.email.endswith("@deleted.invalid"):
        raise HTTPException(status_code=404, detail="Account not found")
    if role_of(user) == "admin":
        raise HTTPException(
            status_code=409,
            detail="অ্যাডমিন অ্যাকাউন্ট স্থগিত করা যায় না / Admin accounts cannot be suspended",
        )
    if user.is_active != payload.is_active:
        user.is_active = payload.is_active
        # Patients must not book or order from an account nobody can open.
        await set_doctor_listed(db, user, listed=payload.is_active)
        await db.execute(
            update(Pharmacy)
            .where(Pharmacy.owner_id == user.id)
            .values(is_active=payload.is_active)
        )
        db.add(
            AuditEvent(
                actor_id=admin_user.id,
                action="activate_account" if payload.is_active else "suspend_account",
                resource_type="user",
                resource_id=str(user.id),
            )
        )
        await db.commit()
    return _account_payload(user)


@router.get("/sos")
async def list_all_sos(
    limit: int = Query(100, ge=1, le=200), db: AsyncSession = Depends(get_db)
):
    """Every alert; the ones that still need help come first."""
    rows = (
        await db.execute(
            select(SosAlert, User)
            .join(User, User.id == SosAlert.user_id)
            .order_by(
                case(
                    (SosAlert.status == "open", 0),
                    (SosAlert.status == "responding", 1),
                    else_=2,
                ),
                SosAlert.created_at.desc(),
            )
            .limit(limit)
        )
    ).all()
    alerts = [admin_payload(alert, requester) for alert, requester in rows]
    return {
        "alerts": alerts,
        "active": sum(alert["status"] in ACTIVE_STATUSES for alert in alerts),
    }


@router.post("/sos/{alert_id}/resolve")
async def resolve_sos(
    alert_id: UUID,
    db: AsyncSession = Depends(get_db),
    admin_user: User = Depends(require_admin),
):
    alert = await db.get(SosAlert, alert_id, with_for_update=True)
    if alert is None:
        raise HTTPException(status_code=404, detail="SOS alert not found")
    if alert.status != "resolved":
        resolve(db, alert, by_admin=True)
        db.add(
            AuditEvent(
                actor_id=admin_user.id,
                action="resolve_sos",
                resource_type="sos_alert",
                resource_id=str(alert.id),
            )
        )
        await db.commit()
    return {"id": str(alert.id), "status": alert.status}


@router.get("/blood")
async def list_all_blood_requests(
    limit: int = Query(100, ge=1, le=200), db: AsyncSession = Depends(get_db)
):
    requests = (
        await db.execute(
            select(BloodRequest)
            .order_by(
                case(
                    (BloodRequest.status == "open", 0),
                    (BloodRequest.status == "accepted", 1),
                    else_=2,
                ),
                BloodRequest.created_at.desc(),
            )
            .limit(limit)
        )
    ).scalars().all()
    return {
        "requests": [
            {
                "id": str(item.id),
                "blood_group": item.blood_group,
                "location": item.location,
                "hospital": item.hospital,
                "urgency": item.urgency,
                "units_needed": item.units_needed,
                "status": item.status,
                "requester_name": item.requester_name,
                "requester_phone": item.requester_phone,
                "donor_name": item.donor_name,
                "donor_phone": item.donor_phone,
                "created_at": (
                    item.created_at.isoformat() if item.created_at else None
                ),
            }
            for item in requests
        ]
    }


class AdminStatsResponse(BaseModel):
    total_suspicious_reports: int
    confirmed_counterfeits: int
    pending_review: int
    medicine_catalog_count: int
    verified_pharmacies: int
    total_pharmacies: int
    final_fedavg_accuracy: Optional[float] = None
    final_fedavg_macro_f1: Optional[float] = None
    rounds: Optional[int] = None
    simulated_nodes: int
    source: str


class SuspiciousReportItem(BaseModel):
    id: str
    barcode: str
    medicine_name: Optional[str] = None
    report_reason: str
    description: Optional[str] = None
    pharmacy_name: Optional[str] = None
    location_area: Optional[str] = None
    is_reviewed: bool
    is_confirmed_suspicious: bool
    created_at: datetime


@router.get("/stats", response_model=AdminStatsResponse)
async def get_admin_stats(db: AsyncSession = Depends(get_db)):
    report_count = await db.scalar(select(func.count(SuspiciousReport.id))) or 0
    confirmed_count = (
        await db.scalar(
            select(func.count(SuspiciousReport.id)).where(
                SuspiciousReport.is_confirmed_suspicious.is_(True)
            )
        )
        or 0
    )
    pending_count = (
        await db.scalar(
            select(func.count(SuspiciousReport.id)).where(
                SuspiciousReport.is_reviewed.is_(False)
            )
        )
        or 0
    )
    medicine_count = await db.scalar(select(func.count(MedicineCatalog.id))) or 0
    total_pharmacies = await db.scalar(select(func.count(Pharmacy.id))) or 0
    verified_pharmacies = (
        await db.scalar(
            select(func.count(Pharmacy.id)).where(Pharmacy.is_verified.is_(True))
        )
        or 0
    )

    federated_path = (
        Path(__file__).resolve().parents[4]
        / "ml"
        / "evaluation"
        / "federated_results_synthetic_demo.json"
    )
    federated_results = {}
    try:
        federated_results = json.loads(federated_path.read_text(encoding="utf-8"))
    except (FileNotFoundError, OSError, json.JSONDecodeError):
        pass

    return AdminStatsResponse(
        total_suspicious_reports=report_count,
        confirmed_counterfeits=confirmed_count,
        pending_review=pending_count,
        medicine_catalog_count=medicine_count,
        verified_pharmacies=verified_pharmacies,
        total_pharmacies=total_pharmacies,
        final_fedavg_accuracy=federated_results.get("final_fedavg_accuracy"),
        final_fedavg_macro_f1=federated_results.get("final_fedavg_macro_f1"),
        rounds=federated_results.get("communication_rounds"),
        simulated_nodes=federated_results.get("num_clients", 3),
        source=(
            "Sample data — Synthetic demo (DS-1, 100 synthetic examples). "
            "Not real clinical data. Metrics are NOT real-world model accuracy."
        ),
    )


@router.get("/suspicious-reports", response_model=List[SuspiciousReportItem])
async def get_suspicious_reports(
    limit: int = Query(50, ge=1, le=100),
    db: AsyncSession = Depends(get_db),
):
    result = await db.execute(
        select(SuspiciousReport)
        .order_by(SuspiciousReport.created_at.desc())
        .limit(limit)
    )
    return [
        SuspiciousReportItem(
            id=str(report.id),
            barcode=report.barcode,
            medicine_name=report.medicine_name,
            report_reason=report.report_reason,
            description=report.description,
            pharmacy_name=report.pharmacy_name,
            location_area=report.location_area,
            is_reviewed=report.is_reviewed,
            is_confirmed_suspicious=report.is_confirmed_suspicious,
            created_at=report.created_at,
        )
        for report in result.scalars().all()
    ]


@router.post("/reports/{report_id}/confirm")
async def confirm_suspicious_report(
    report_id: str,
    db: AsyncSession = Depends(get_db),
    admin_user=Depends(require_admin),
):
    try:
        report_uuid = UUID(report_id)
    except ValueError as error:
        raise HTTPException(
            status_code=400, detail="Invalid report UUID format"
        ) from error

    report = await db.scalar(
        select(SuspiciousReport).where(SuspiciousReport.id == report_uuid)
    )
    if report is None:
        raise HTTPException(status_code=404, detail="Report not found")

    report.is_reviewed = True
    report.is_confirmed_suspicious = True
    report.reviewed_by = admin_user.id
    report.reviewed_at = datetime.utcnow()
    db.add(
        AuditEvent(
            actor_id=admin_user.id,
            action="confirm_suspicious_report",
            resource_type="suspicious_report",
            resource_id=str(report.id),
            details={"decision": "confirmed"},
        )
    )
    await db.commit()
    return {
        "success": True,
        "message": f"Report {report_id} marked as confirmed counterfeit.",
    }


@router.post("/reports/{report_id}/dismiss")
async def dismiss_suspicious_report(
    report_id: str,
    db: AsyncSession = Depends(get_db),
    admin_user=Depends(require_admin),
):
    try:
        report_uuid = UUID(report_id)
    except ValueError as error:
        raise HTTPException(
            status_code=400, detail="Invalid report UUID format"
        ) from error

    report = await db.scalar(
        select(SuspiciousReport).where(SuspiciousReport.id == report_uuid)
    )
    if report is None:
        raise HTTPException(status_code=404, detail="Report not found")

    report.is_reviewed = True
    report.is_confirmed_suspicious = False
    report.reviewed_by = admin_user.id
    report.reviewed_at = datetime.utcnow()
    db.add(
        AuditEvent(
            actor_id=admin_user.id,
            action="dismiss_suspicious_report",
            resource_type="suspicious_report",
            resource_id=str(report.id),
            details={"decision": "dismissed"},
        )
    )
    await db.commit()
    return {
        "success": True,
        "message": f"Report {report_id} dismissed.",
    }
