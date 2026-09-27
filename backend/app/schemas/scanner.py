from datetime import datetime
from enum import Enum
from typing import List, Optional
from uuid import UUID

from pydantic import BaseModel


class ScanStatus(str, Enum):
    CATALOG_MATCH = "catalog_match"
    CATALOG_MATCH_UNVERIFIED = "catalog_match_unverified"
    EXPIRED = "expired"
    PRICE_MISMATCH = "price_mismatch"
    PREVIOUSLY_REPORTED = "previously_reported"
    SUSPICIOUS = "suspicious"
    UNVERIFIED = "unverified"


class ScanStatusInfo(BaseModel):
    status: ScanStatus
    label: str
    color: str
    icon: str


SCAN_STATUS_MAP = {
    ScanStatus.CATALOG_MATCH: ScanStatusInfo(
        status=ScanStatus.CATALOG_MATCH,
        label="Catalog match — information found",
        color="blue",
        icon="📋",
    ),
    ScanStatus.CATALOG_MATCH_UNVERIFIED: ScanStatusInfo(
        status=ScanStatus.CATALOG_MATCH_UNVERIFIED,
        label="Information found but package unverified",
        color="orange",
        icon="⚠️",
    ),
    ScanStatus.EXPIRED: ScanStatusInfo(
        status=ScanStatus.EXPIRED,
        label="Expired medicine detected",
        color="red",
        icon="📅",
    ),
    ScanStatus.PRICE_MISMATCH: ScanStatusInfo(
        status=ScanStatus.PRICE_MISMATCH,
        label="Price mismatch detected",
        color="orange",
        icon="💰",
    ),
    ScanStatus.PREVIOUSLY_REPORTED: ScanStatusInfo(
        status=ScanStatus.PREVIOUSLY_REPORTED,
        label="Previously reported as suspicious",
        color="red",
        icon="🔴",
    ),
    ScanStatus.SUSPICIOUS: ScanStatusInfo(
        status=ScanStatus.SUSPICIOUS,
        label="Suspicious — professional verification recommended",
        color="red",
        icon="🚨",
    ),
    ScanStatus.UNVERIFIED: ScanStatusInfo(
        status=ScanStatus.UNVERIFIED,
        label="Unverified — not found in catalog",
        color="grey",
        icon="❓",
    ),
}


class MedicineBasicInfo(BaseModel):
    id: UUID
    brand_name: str
    generic_name: str
    manufacturer: Optional[str] = None
    strength: Optional[str] = None
    dosage_form: Optional[str] = None
    price_mrp: Optional[float] = None
    barcode: Optional[str] = None

    model_config = {"from_attributes": True}


class ScanResultResponse(BaseModel):
    status: str
    status_label: str
    status_color: str
    status_icon: str
    medicine: Optional[MedicineBasicInfo] = None
    risk_signals: List[str]
    trust_indicators: List[str]
    suspicious_report_count: int
    disclaimer: str
    scan_id: str
    barcode_scanned: str
    scanned_at: datetime

    model_config = {"from_attributes": True}


class SuspiciousReportCreate(BaseModel):
    barcode: str
    medicine_name: Optional[str] = None
    report_reason: str
    description: Optional[str] = None
    pharmacy_name: Optional[str] = None
    location_area: Optional[str] = None
    is_anonymous: bool = True


class SuspiciousReportResponse(BaseModel):
    id: str
    barcode: str
    report_reason: str
    is_anonymous: bool
    created_at: datetime
    message: str

    model_config = {"from_attributes": True}
