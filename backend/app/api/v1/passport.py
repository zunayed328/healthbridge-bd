"""
Cryptographic Passport Endpoints
- POST /passport/verify-qr: Verifies signed QR payloads & clone risk
- GET /passport/demo-qr: Generates sample signed QR payload for presentation demo
"""

from datetime import datetime
from typing import Any, Dict, Optional

from fastapi import APIRouter
from pydantic import BaseModel

from app.core.crypto_passport import (
    generate_signed_medicine_passport,
    verify_medicine_passport_signature,
)

router = APIRouter(prefix="/passport", tags=["Crypto Passport"])
_SERIAL_SCAN_LOG: Dict[str, int] = {}
_MAX_TRACKED_SERIALS = 10_000


class QRVerifyRequest(BaseModel):
    payload: Dict[str, Any]
    sig: str
    pk: str
    scan_location: Optional[str] = "Dhanmondi, Dhaka"


class QRVerifyResponse(BaseModel):
    is_signature_valid: bool
    is_cloned_risk: bool
    status_label: str
    status_color: str
    message: str
    serial_number: str
    total_scans_recorded: int
    verified_at: datetime
    disclaimer: str


@router.get("/demo-qr")
async def get_demo_signed_qr():
    """Generate a live signed medicine QR payload for demonstration."""
    return generate_signed_medicine_passport(
        brand_name="Napa 500mg",
        batch_number="BEX-2026-X99",
        expiry_date="2028-12-31",
        serial_number="SN-9988776655",
        issuer_id="BEXIMCO_BD_DEMO",
    )


@router.post("/verify-qr", response_model=QRVerifyResponse)
async def verify_signed_qr(request: QRVerifyRequest):
    """Verify an Ed25519 signature and detect serial replay."""
    signature_valid, signature_message = verify_medicine_passport_signature(
        request.payload, request.sig, request.pk
    )
    serial = str(request.payload.get("serial", "UNKNOWN_SERIAL"))[:100]
    now = datetime.utcnow()
    if signature_valid:
        if (
            serial not in _SERIAL_SCAN_LOG
            and len(_SERIAL_SCAN_LOG) >= _MAX_TRACKED_SERIALS
        ):
            _SERIAL_SCAN_LOG.pop(next(iter(_SERIAL_SCAN_LOG)))
        _SERIAL_SCAN_LOG[serial] = _SERIAL_SCAN_LOG.get(serial, 0) + 1

    total_scans = _SERIAL_SCAN_LOG.get(serial, 0)
    cloned_risk = total_scans > 3
    if not signature_valid:
        status_label = "🔴 Signature not valid — Sample data"
        status_color = "red"
        message = "The QR signature could not be confirmed. Ask a pharmacist before use."
    elif cloned_risk:
        status_label = "⚠️ Clone Risk Alert — Serial Replay Detected"
        status_color = "orange"
        message = (
            f"Signature valid, but serial number '{serial}' was scanned "
            f"{total_scans} times across different locations."
        )
    else:
        status_label = "Signature valid — Sample data"
        status_color = "green"
        message = (
            "The sample QR signature is valid. "
            "This is not proof that the medicine is genuine."
        )

    return QRVerifyResponse(
        is_signature_valid=signature_valid,
        is_cloned_risk=cloned_risk,
        status_label=status_label,
        status_color=status_color,
        message=message,
        serial_number=serial,
        total_scans_recorded=total_scans,
        verified_at=now,
        disclaimer=(
            "Research prototype demonstrating Ed25519 asymmetric cryptography "
            "and serial replay detection."
        ),
    )
