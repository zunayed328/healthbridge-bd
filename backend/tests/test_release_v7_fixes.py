import sys
import uuid
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import AsyncMock

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.api.v1.auth import login
from app.core.security import ACCESS_TOKEN_EXPIRE_MINUTES, decode_token, get_password_hash
from app.schemas.user import LoginRequest
from app.services import health_chat_service
from app.services.triage_service import assess_symptoms


class _Result:
    def __init__(self, value):
        self.value = value

    def scalar_one_or_none(self):
        return self.value


@pytest.fixture
def anyio_backend():
    return "asyncio"


def test_access_token_expiration_is_30_days():
    assert ACCESS_TOKEN_EXPIRE_MINUTES == 43200


@pytest.mark.anyio
async def test_login_supports_email_and_bangladesh_phone_without_otp():
    user = SimpleNamespace(
        id=uuid.uuid4(),
        email="patient@example.com",
        phone_number="+8801712345678",
        password_hash=get_password_hash("secret123"),
        is_active=True,
    )
    db = AsyncMock()
    db.execute.side_effect = [_Result(user), _Result(user)]

    email_token = await login(
        LoginRequest(email="PATIENT@example.com", password="secret123"),
        db,
    )
    phone_token = await login(
        LoginRequest(email="01712345678", password="secret123"),
        db,
    )

    assert decode_token(email_token["access_token"])["sub"] == str(user.id)
    assert decode_token(phone_token["access_token"])["sub"] == str(user.id)


@pytest.mark.anyio
async def test_health_chat_provides_bangla_home_first_aid_for_non_emergency(
    monkeypatch,
):
    monkeypatch.setattr(health_chat_service.settings, "GEMINI_API_KEY", "")
    monkeypatch.setattr(
        health_chat_service, "_find_medicines", AsyncMock(return_value=[])
    )
    monkeypatch.setattr(
        health_chat_service, "_find_doctors", AsyncMock(return_value=[])
    )

    response = await health_chat_service.answer_health_chat(
        "অ্যাসিডিটি ও জ্বর হলে কী করব?",
        AsyncMock(),
    )

    assert response["emergency"] is False
    assert "প্রাথমিক চিকিৎসা ও করণীয়" in response["answer"]
    assert "ORS" in response["answer"] or "পানি" in response["answer"]


def test_triage_provides_home_care_for_non_emergency_and_empty_for_emergency():
    mild = assess_symptoms("I have acidity and mild headache")
    assert mild["triage_category"] != "emergency"
    assert len(mild["home_care"]) >= 3

    emergency = assess_symptoms("বুকে ব্যথা এবং শ্বাসকষ্ট হচ্ছে")
    assert emergency["triage_category"] == "emergency"
    assert emergency["home_care"] == []
