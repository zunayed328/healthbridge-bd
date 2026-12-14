import sys
from datetime import datetime, timezone
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import AsyncMock

import pytest
from fastapi import HTTPException

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.api.v1 import auth
from app.api.v1.auth import OtpSendRequest, OtpVerifyRequest, send_otp, verify_otp
from app.core import email


@pytest.fixture
def anyio_backend():
    return "asyncio"


def _otp_user():
    return SimpleNamespace(
        email="otp-smoke@example.com",
        full_name="Sample User",
        is_verified=False,
        email_otp_hash=None,
        email_otp_expires_at=None,
        email_otp_last_sent_at=None,
        email_otp_attempts=0,
    )


@pytest.mark.anyio
async def test_otp_is_stored_as_a_hash_and_never_returned_to_the_client(monkeypatch):
    user = _otp_user()
    db = AsyncMock()
    db.scalar.return_value = user
    delivered = {}

    async def capture_email(recipient, code, *, recipient_name=None):
        delivered.update(recipient=recipient, code=code)
        return True

    monkeypatch.setattr(auth, "send_otp_email", capture_email)

    result = await send_otp(OtpSendRequest(email=user.email), db)

    assert result["resend_after_seconds"] > 0
    assert "demo_code" not in result
    assert user.email_otp_hash != delivered["code"]
    assert user.email_otp_attempts == 0
    assert delivered["recipient"] == user.email
    db.commit.assert_awaited_once()

    verified = await verify_otp(
        OtpVerifyRequest(email=user.email, code=delivered["code"]),
        db,
    )

    assert verified == {"verified": True}
    assert user.is_verified is True
    assert user.email_otp_hash is None
    assert db.commit.await_count == 2


@pytest.mark.anyio
async def test_otp_resend_observes_the_configured_cooldown(monkeypatch):
    user = _otp_user()
    user.email_otp_last_sent_at = datetime.now(timezone.utc)
    db = AsyncMock()
    db.scalar.return_value = user

    with pytest.raises(HTTPException) as error:
        await send_otp(OtpSendRequest(email=user.email), db)

    assert error.value.status_code == 429
    assert "Retry-After" in error.value.headers
    db.commit.assert_not_awaited()


@pytest.mark.anyio
async def test_otp_verification_limits_failed_attempts(monkeypatch):
    user = _otp_user()
    user.email_otp_hash = auth._otp_hash(user.email, "123456")
    user.email_otp_expires_at = datetime.now(timezone.utc).replace(
        year=datetime.now(timezone.utc).year + 1
    )
    db = AsyncMock()
    db.scalar.return_value = user
    monkeypatch.setattr(auth.settings, "OTP_MAX_ATTEMPTS", 1)

    with pytest.raises(HTTPException) as error:
        await verify_otp(
            OtpVerifyRequest(email=user.email, code="654321"),
            db,
        )

    assert error.value.status_code == 429
    assert user.email_otp_attempts == 1
    db.commit.assert_awaited_once()


@pytest.mark.anyio
async def test_missing_smtp_password_uses_console_fallback(monkeypatch, caplog):
    monkeypatch.setattr(email.settings, "SMTP_PASSWORD", "")
    code = "481205"

    with caplog.at_level("WARNING"):
        sent = await email.send_otp_email("otp@example.com", code)

    assert sent is False
    assert code in caplog.text
