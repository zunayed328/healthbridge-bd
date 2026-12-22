import asyncio
import html
import logging
import os
import secrets
import smtplib
import ssl
import sys
from email.message import EmailMessage
from email.utils import formataddr

from app.core.config import settings

logger = logging.getLogger(__name__)


class EmailDeliveryError(Exception):
    pass


def create_otp() -> str:
    return f"{secrets.randbelow(1_000_000):06d}"


async def send_otp_email(
    recipient: str,
    code: str,
    *,
    recipient_name: str | None = None,
    purpose: str = "verification",
) -> bool:
    testing = "pytest" in sys.modules or bool(os.getenv("PYTEST_CURRENT_TEST"))
    if not settings.SMTP_PASSWORD or testing:
        if settings.DEBUG or testing:
            logger.warning(
                "Email OTP console fallback for %s: %s",
                recipient,
                code,
            )
        else:
            logger.error(
                "SMTP_PASSWORD is not set, so a one-time code was not delivered"
            )
        return False

    sender = settings.SMTP_FROM_EMAIL or settings.SMTP_USERNAME
    if not sender:
        raise EmailDeliveryError("SMTP_FROM_EMAIL or SMTP_USERNAME is required")

    safe_name = html.escape(recipient_name or "HealthBridge member")
    expiry_minutes = max(1, (settings.OTP_EXPIRE_SECONDS + 59) // 60)
    message = EmailMessage()
    message["Subject"] = (
        "Your HealthBridge BD password reset code"
        if purpose == "password reset"
        else "Your HealthBridge BD verification code"
    )
    message["From"] = formataddr((settings.SMTP_FROM_NAME, sender))
    message["To"] = recipient
    message.set_content(
        f"Hello {recipient_name or 'HealthBridge member'},\n\n"
        f"Your HealthBridge BD {purpose} code is {code}.\n"
        f"It expires in {expiry_minutes} minute(s). If you did not request it, "
        "you can ignore this email.\n"
    )
    message.add_alternative(
        "<!doctype html><html><body>"
        f"<p>Hello {safe_name},</p>"
        f"<p>Your HealthBridge BD {html.escape(purpose)} code is:</p>"
        f'<p style="font-size:28px;font-weight:bold;letter-spacing:6px">{code}</p>'
        f"<p>This code expires in {expiry_minutes} minute(s). "
        "If you did not request it, you can ignore this email.</p>"
        "</body></html>",
        subtype="html",
    )

    smtp = None
    try:
        smtp = await asyncio.to_thread(
            smtplib.SMTP,
            settings.SMTP_HOST,
            settings.SMTP_PORT,
            timeout=15,
        )
        await asyncio.to_thread(smtp.ehlo)
        if settings.SMTP_USE_TLS:
            await asyncio.to_thread(
                smtp.starttls,
                context=ssl.create_default_context(),
            )
            await asyncio.to_thread(smtp.ehlo)
        await asyncio.to_thread(
            smtp.login,
            settings.SMTP_USERNAME,
            settings.SMTP_PASSWORD,
        )
        await asyncio.to_thread(smtp.send_message, message)
    except (OSError, smtplib.SMTPException, ssl.SSLError) as error:
        raise EmailDeliveryError("SMTP could not send the verification email") from error
    finally:
        if smtp is not None:
            await asyncio.to_thread(smtp.close)
    return True
