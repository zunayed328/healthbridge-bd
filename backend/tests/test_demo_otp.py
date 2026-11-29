import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.api.v1.auth import (
    OtpSendRequest,
    OtpVerifyRequest,
    send_demo_otp,
    verify_demo_otp,
)


@pytest.fixture
def anyio_backend():
    return "asyncio"


@pytest.mark.anyio
async def test_demo_otp_code_is_available_for_the_demo_flow():
    email = "otp-smoke@example.test"
    sent = await send_demo_otp(OtpSendRequest(email=email))

    assert sent["data_label"] == "Demo OTP"
    assert len(sent["demo_code"]) == 6
    verified = await verify_demo_otp(
        OtpVerifyRequest(email=email, code=sent["demo_code"])
    )
    assert verified["verified"] is True
