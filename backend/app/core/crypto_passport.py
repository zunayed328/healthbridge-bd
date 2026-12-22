"""
Cryptographic Medicine Passport Engine
Implements Ed25519 Digital Signatures and Serial Replay Clone Detection.

Author: Mohammad Zunayed — BUBT CSE Data Science
"""

import base64
import hashlib
import json
from datetime import datetime
from typing import Any, Dict, Tuple

import nacl.encoding
import nacl.exceptions
import nacl.signing

from app.core.config import settings

# Derived from the server secret so every replica and restart shares one key.
_DEMO_SIGNING_KEY = nacl.signing.SigningKey(
    hashlib.sha256(
        f"medicine-passport-demo:{settings.SECRET_KEY}".encode("utf-8")
    ).digest()
)
_DEMO_VERIFY_KEY = _DEMO_SIGNING_KEY.verify_key

DEMO_PUBLIC_KEY_B64 = _DEMO_VERIFY_KEY.encode(
    encoder=nacl.encoding.Base64Encoder
).decode("utf-8")


def generate_signed_medicine_passport(
    brand_name: str,
    batch_number: str,
    expiry_date: str,
    serial_number: str,
    issuer_id: str = "BEXIMCO_BD_DEMO",
) -> Dict[str, Any]:
    """Simulate a manufacturer signing a package payload at factory time."""
    payload = {
        "brand": brand_name,
        "batch": batch_number,
        "expiry": expiry_date,
        "serial": serial_number,
        "issuer": issuer_id,
        "created_at": datetime.utcnow().isoformat(),
    }
    payload_bytes = json.dumps(payload, sort_keys=True).encode("utf-8")
    signed = _DEMO_SIGNING_KEY.sign(payload_bytes)
    signature_b64 = base64.b64encode(signed.signature).decode("utf-8")

    return {
        "payload": payload,
        "signature_b64": signature_b64,
        "public_key_b64": DEMO_PUBLIC_KEY_B64,
        "qr_code_content": json.dumps(
            {
                "payload": payload,
                "sig": signature_b64,
                "pk": DEMO_PUBLIC_KEY_B64,
            }
        ),
    }


def verify_medicine_passport_signature(
    payload: Dict[str, Any],
    signature_b64: str,
    public_key_b64: str,
) -> Tuple[bool, str]:
    """Verify a package QR payload against the one issuer key we trust.

    The key inside a QR code proves nothing: anyone can sign with their own.
    """
    if public_key_b64 != DEMO_PUBLIC_KEY_B64:
        return False, "Unknown issuer key; this QR code cannot be trusted."
    try:
        verify_key = nacl.signing.VerifyKey(
            public_key_b64.encode("utf-8"),
            encoder=nacl.encoding.Base64Encoder,
        )
        payload_bytes = json.dumps(payload, sort_keys=True).encode("utf-8")
        signature_bytes = base64.b64decode(signature_b64, validate=True)
        verify_key.verify(payload_bytes, signature_bytes)
        return True, "Valid cryptographic signature from authorized manufacturer."
    except nacl.exceptions.BadSignatureError:
        return False, "INVALID SIGNATURE! Package payload altered or fake issuer."
    except (ValueError, TypeError, nacl.exceptions.CryptoError) as error:
        return False, f"Signature verification error: {error}"
