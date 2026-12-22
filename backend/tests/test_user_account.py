import sys
import uuid
from pathlib import Path
from unittest.mock import AsyncMock

import pytest
from fastapi.testclient import TestClient

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.api.v1 import auth, users
from app.core.database import get_db
from app.core.dependencies import get_current_user
from app.core.security import (
    decode_token,
    password_fingerprint,
    verify_password,
)
from app.main import app
from app.models.user import User


@pytest.fixture
def anyio_backend():
    return "asyncio"


def _user(**overrides):
    values = {
        "id": uuid.uuid4(),
        "email": "account@example.com",
        "full_name": "Sample Account",
        "phone_number": "+8801712345678",
        "address": None,
        "blood_group": None,
        "allergies": None,
        "emergency_contact": None,
        "avatar_url": None,
        "is_active": True,
        "is_verified": True,
        "password_hash": "old-hash",
        "firebase_uid": None,
        "email_otp_hash": None,
        "email_otp_expires_at": None,
        "email_otp_last_sent_at": None,
        "email_otp_attempts": 0,
        "role": None,
    }
    values.update(overrides)
    return User(**values)


@pytest.fixture
def client(monkeypatch):
    user = _user()
    db = AsyncMock()
    monkeypatch.setattr(users.settings, "UPLOADS_DIR", "uploads")
    app.dependency_overrides[get_current_user] = lambda: user
    app.dependency_overrides[get_db] = lambda: db
    yield TestClient(app), user, db
    app.dependency_overrides.pop(get_current_user, None)
    app.dependency_overrides.pop(get_db, None)


def test_profile_update_persists_requested_user_fields(client):
    test_client, user, db = client
    response = test_client.put(
        "/api/v1/users/me",
        json={
            "full_name": "Updated Name",
            "phone": "01712345678",
            "address": "Dhaka",
            "blood_group": "B+",
            "allergies": "Pollen",
            "emergency_contact": "01812345678",
        },
    )

    assert response.status_code == 200
    assert response.json()["full_name"] == "Updated Name"
    assert response.json()["phone_number"] == "+8801712345678"
    assert response.json()["address"] == "Dhaka"
    assert response.json()["blood_group"] == "B+"
    assert response.json()["allergies"] == "Pollen"
    assert response.json()["emergency_contact"] == "01812345678"
    assert user.phone_number == "+8801712345678"
    db.commit.assert_awaited_once()


def test_profile_update_rejects_invalid_phone(client):
    test_client, _, _ = client
    response = test_client.put(
        "/api/v1/users/me",
        json={"phone": "not-a-phone"},
    )

    assert response.status_code == 422


def test_avatar_upload_rejects_oversized_content(client):
    test_client, _, _ = client
    response = test_client.post(
        "/api/v1/users/me/avatar",
        files={"file": ("avatar.jpg", b"x" * (5 * 1024 * 1024 + 1), "image/jpeg")},
    )

    assert response.status_code == 413


def test_avatar_upload_rejects_mismatched_image_content(client):
    test_client, _, _ = client
    response = test_client.post(
        "/api/v1/users/me/avatar",
        files={"file": ("avatar.jpg", b"not an image", "image/jpeg")},
    )

    assert response.status_code == 415


def test_avatar_upload_stores_supported_image_and_returns_public_url(
    client,
    monkeypatch,
    tmp_path,
):
    test_client, _, _ = client
    monkeypatch.setattr(users.settings, "UPLOADS_DIR", str(tmp_path))

    response = test_client.post(
        "/api/v1/users/me/avatar",
        files={"file": ("avatar.png", b"\x89PNG\r\n\x1a\nimage", "image/png")},
    )

    assert response.status_code == 200
    avatar_url = response.json()["avatar_url"]
    stored_image = tmp_path / "avatars" / Path(avatar_url).name
    assert avatar_url.startswith("/uploads/avatars/")
    assert stored_image.read_bytes() == b"\x89PNG\r\n\x1a\nimage"


def test_change_password_is_available_at_requested_route(client):
    test_client, user, db = client
    user.password_hash = auth.get_password_hash("current-password")

    response = test_client.post(
        "/api/v1/auth/change-password",
        json={
            "current_password": "current-password",
            "new_password": "new-password",
        },
    )

    assert response.status_code == 200
    body = response.json()
    assert body["changed"] is True
    assert decode_token(body["access_token"])["pwd"] == password_fingerprint(
        user.password_hash
    )
    assert verify_password("new-password", user.password_hash)
    db.commit.assert_awaited_once()


@pytest.mark.anyio
async def test_password_reset_uses_and_consumes_email_otp(monkeypatch):
    user = _user(password_hash=auth.get_password_hash("old-password"))
    db = AsyncMock()
    db.scalar.return_value = user
    sent = {}

    async def send_code(found_user, code):
        sent.update(email=found_user.email, code=code)
        return True

    monkeypatch.setattr(auth, "_send_password_reset_otp", send_code)
    result = await auth.forgot_password(
        auth.OtpSendRequest(email=user.email),
        db,
    )

    assert result == {
        "message": "If the account exists, a password reset code was sent."
    }
    assert sent["email"] == user.email
    assert user.email_otp_hash == auth._otp_hash(user.email, sent["code"])

    result = await auth.reset_password(
        auth.PasswordResetRequest(
            email=user.email,
            code=sent["code"],
            new_password="new-password",
        ),
        db,
    )

    assert result == {"reset": True}
    assert verify_password("new-password", user.password_hash)
    assert user.email_otp_hash is None
    assert user.email_otp_expires_at is None
    assert db.commit.await_count == 2


@pytest.mark.anyio
async def test_unknown_forgot_password_email_is_not_disclosed():
    db = AsyncMock()
    db.scalar.return_value = None

    result = await auth.forgot_password(
        auth.OtpSendRequest(email="missing@example.com"),
        db,
    )

    assert result == {
        "message": "If the account exists, a password reset code was sent."
    }
    db.commit.assert_not_awaited()


@pytest.mark.anyio
async def test_delete_account_removes_profile_identity_and_disables_login():
    user = _user()
    db = AsyncMock()

    await users.delete_me(user, db)

    assert user.is_active is False
    assert user.full_name is None
    assert user.phone_number is None
    assert user.email.endswith("@deleted.invalid")
    assert user.password_hash is None
    assert user.avatar_url is None
    db.commit.assert_awaited_once()
    db.execute.assert_awaited()
