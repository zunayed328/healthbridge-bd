import sys
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.main import app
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


def test_legacy_demo_otp_routes_return_and_verify_the_code():
    client = TestClient(app)
    email = "otp-route@example.test"

    sent = client.post("/api/v1/auth/send-otp", json={"email": email})

    assert sent.status_code == 200
    code = sent.json()["demo_code"]
    assert len(code) == 6
    verified = client.post(
        "/api/v1/auth/verify-otp",
        json={"email": email, "code": code},
    )
    assert verified.status_code == 200
    assert verified.json()["verified"] is True
