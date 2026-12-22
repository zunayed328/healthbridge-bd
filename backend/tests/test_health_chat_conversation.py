"""Multi-turn health chat: safety rules, storage, privacy and AI limits."""

import uuid
from types import SimpleNamespace
from unittest.mock import AsyncMock, Mock

import httpx
import pytest
from fastapi import HTTPException
from fastapi.testclient import TestClient
from pydantic import ValidationError
from sqlalchemy.exc import IntegrityError

from app.api.v1 import health_chat, users
from app.core.database import get_db
from app.core.dependencies import get_current_user
from app.main import app
from app.models.chat import ChatMessage, ChatSession
from app.schemas.health_chat import ChatMessageCreate, ChatTurnResponse
from app.services import chat_conversation as chat


@pytest.fixture
def anyio_backend():
    return "asyncio"


def _said(text, triage="routine_review"):
    return SimpleNamespace(role="user", text=text, triage_category=triage, details={})


def _replied(text, triage="routine_review", **details):
    return SimpleNamespace(
        role="assistant", text=text, triage_category=triage, details=details
    )


class _Result:
    def __init__(self, rows):
        self.rows = rows

    def scalars(self):
        return self

    def all(self):
        return self.rows

    def scalar_one_or_none(self):
        return self.rows[0] if self.rows else None


@pytest.fixture
def conversation(monkeypatch):
    """A fake store that keeps what send_message adds."""
    rows: list = []
    db = AsyncMock()
    db.add = Mock(side_effect=rows.append)

    async def find_turn(_db, _user, client_id):
        sessions = {row.id: row for row in rows if isinstance(row, ChatSession)}
        return {
            row.role: (row, sessions[row.session_id])
            for row in rows
            if isinstance(row, ChatMessage) and row.client_message_id == client_id
        }

    async def history(_db, session_id, exclude):
        return [
            row
            for row in rows
            if isinstance(row, ChatMessage)
            and row.session_id == session_id
            and row.client_message_id != exclude
        ]

    async def owned(_db, user, session_id):
        for row in rows:
            if (
                isinstance(row, ChatSession)
                and row.id == session_id
                and row.user_id == user.id
            ):
                return row
        raise HTTPException(status_code=404, detail="Chat not found")

    monkeypatch.setattr(chat, "_find_turn", find_turn)
    monkeypatch.setattr(chat, "_history", history)
    monkeypatch.setattr(chat, "owned_session", owned)
    monkeypatch.setattr(chat, "_find_medicines", AsyncMock(return_value=[]))
    monkeypatch.setattr(chat, "_find_doctors", AsyncMock(return_value=[]))
    monkeypatch.setattr(chat.settings, "GEMINI_API_KEY", "")
    user = SimpleNamespace(id=uuid.uuid4())

    async def send(message, session_id=None, client_id=None, consent=False, by=None):
        result = await chat.send_message(
            ChatMessageCreate(
                message=message,
                client_message_id=client_id or uuid.uuid4(),
                session_id=session_id,
                ai_consent=consent,
            ),
            by or user,
            db,
        )
        ChatTurnResponse.model_validate(result)
        return result

    return SimpleNamespace(send=send, rows=rows, db=db, user=user)


@pytest.mark.parametrize(
    "message",
    [
        "বুকে ব্যথা হচ্ছে",
        "no chest pain but shortness of breath",
        "no, chest pain",
        "জ্ঞান নেই",
        "বুকে ব্যথা নেই কিন্তু শ্বাসকষ্ট হচ্ছে",
        "amar buke betha",
        "shashkosto hocche",
        "chest pain? no",
    ],
)
def test_danger_signs_are_emergencies(message):
    assert chat.assess_turn(message, []).emergency


@pytest.mark.parametrize(
    "message",
    [
        "no chest pain",
        "I don't have chest pain or shortness of breath",
        "না, শ্বাসকষ্ট নেই",
        "শ্বাসকষ্ট বা বুকে ব্যথা নেই",
        "না, এসব লক্ষণ নেই",
    ],
)
def test_a_clear_denial_is_not_an_emergency(message):
    assert not chat.assess_turn(message, [_said("আমার জ্বর")]).emergency


def test_short_answers_are_read_with_the_question():
    asked = _replied("Is there any chest pain or trouble breathing?")
    assert chat.assess_turn("yes", [_said("fever"), asked]).emergency
    assert not chat.assess_turn("no", [_said("fever"), asked]).emergency
    assert not chat.assess_turn("yes", [_said("fever"), _replied("Better?")]).emergency
    assert chat.assess_turn("বুকে", [_said("খুব ব্যথা হচ্ছে")]).emergency
    # Heartburn is not chest pain.
    assert not chat.assess_turn("বুক জ্বালা", [_said("ব্যথা হচ্ছে")]).emergency


def test_signs_combine_across_messages():
    result = chat.assess_turn("bleeding", [_said("I am pregnant", "urgent")])
    assert result.red_flags == ["Bleeding during pregnancy"]
    assert chat.assess_turn("৫ দিন হলো", [_said("আমার জ্বর")]).category == "urgent"
    assert chat.assess_turn("২ দিন হলো", [_said("আমার জ্বর")]).category == (
        "routine_review"
    )


@pytest.mark.anyio
async def test_a_conversation_keeps_context_and_history(conversation):
    first = await conversation.send("আমার জ্বর")
    session_id = uuid.UUID(first["session"]["id"])
    assert first["reply"]["source"] == "rules"
    assert [card["id"] for card in first["reply"]["first_aid_cards"]] == ["fever"]
    assert "না, এসব লক্ষণ নেই" in first["reply"]["quick_replies"]

    second = await conversation.send("না, এসব লক্ষণ নেই", session_id)
    assert second["session"]["id"] == first["session"]["id"]
    assert second["reply"]["triage_category"] == "routine_review"
    assert second["reply"]["text"] != first["reply"]["text"]
    # The same card is not repeated.
    assert second["reply"]["first_aid_cards"] == []

    third = await conversation.send("৩ দিনের বেশি হয়েছে", session_id)
    assert third["reply"]["triage_category"] == "urgent"
    assert third["session"]["highest_triage"] == "urgent"
    assert "৩ দিনের বেশি হয়েছে" not in third["reply"]["quick_replies"]

    messages = [row for row in conversation.rows if isinstance(row, ChatMessage)]
    assert [row.role for row in messages] == ["user", "assistant"] * 3


@pytest.mark.anyio
async def test_yes_to_danger_signs_escalates_and_stays_visible(
    conversation, monkeypatch
):
    monkeypatch.setattr(chat.settings, "GEMINI_API_KEY", "configured")
    ai = AsyncMock(return_value="AI text")
    first = await conversation.send("I have a fever")
    session_id = uuid.UUID(first["session"]["id"])
    monkeypatch.setattr(chat, "ai_reply", ai)

    danger = await conversation.send("Yes, one of these", session_id, consent=True)
    assert danger["reply"]["emergency"] is True
    assert "999" in danger["reply"]["text"]
    assert danger["reply"]["first_aid_cards"][0]["emergency"] is True
    assert danger["reply"]["quick_replies"] == []

    for _ in range(3):
        later = await conversation.send("ok thanks", session_id, consent=True)
        assert later["reply"]["emergency"] is True
        assert later["reply"]["first_aid_cards"]
    # No AI wording is used while the emergency is open.
    ai.assert_not_awaited()

    after = await conversation.send("ok thanks", session_id, consent=True)
    assert after["reply"]["emergency"] is False
    assert after["session"]["highest_triage"] == "emergency"


@pytest.mark.anyio
async def test_self_harm_gets_a_supportive_reply_with_999(conversation):
    reply = (await conversation.send("আমি আর বাঁচতে চাই না"))["reply"]
    assert reply["emergency"] is True
    assert "৯৯৯" in reply["text"] and "একা" in reply["text"]
    assert reply["first_aid_cards"][0]["id"] == "self_harm"


@pytest.mark.anyio
async def test_a_resent_message_is_answered_once(conversation):
    client_id = uuid.uuid4()
    first = await conversation.send("I have a fever", client_id=client_id)
    count = len(conversation.rows)
    again = await conversation.send("I have a fever", client_id=client_id)
    assert again == first
    assert len(conversation.rows) == count


@pytest.mark.anyio
async def test_a_message_saved_without_a_reply_is_answered_on_retry(conversation):
    client_id = uuid.uuid4()
    await conversation.send("I have a fever", client_id=client_id)
    conversation.rows.pop()  # the connection dropped before the reply was saved
    retried = await conversation.send("I have a fever", client_id=client_id)
    assert retried["reply"]["text"]
    roles = [row.role for row in conversation.rows if isinstance(row, ChatMessage)]
    assert roles == ["user", "assistant"]


@pytest.mark.anyio
async def test_a_chat_deleted_during_the_reply_is_reported(conversation):
    conversation.db.commit.side_effect = [
        None,
        IntegrityError("insert", {}, Exception("foreign key")),
    ]
    original = chat._find_turn
    calls = []

    async def find_turn(*args):
        calls.append(1)
        return await original(*args) if len(calls) == 1 else {}

    chat._find_turn, restore = find_turn, original
    try:
        with pytest.raises(HTTPException) as error:
            await conversation.send("I have a fever")
    finally:
        chat._find_turn = restore
    assert error.value.status_code == 404
    conversation.db.rollback.assert_awaited_once()


@pytest.mark.anyio
async def test_another_users_chat_cannot_be_used(conversation):
    first = await conversation.send("I have a fever")
    with pytest.raises(HTTPException) as error:
        await conversation.send(
            "hello",
            uuid.UUID(first["session"]["id"]),
            by=SimpleNamespace(id=uuid.uuid4()),
        )
    assert error.value.status_code == 404


@pytest.mark.anyio
async def test_nothing_goes_to_the_ai_without_consent(conversation, monkeypatch):
    monkeypatch.setattr(chat.settings, "GEMINI_API_KEY", "configured")
    ai = AsyncMock(return_value="Rest and drink water.")
    monkeypatch.setattr(chat, "ai_reply", ai)

    declined = await conversation.send("I have a cough")
    ai.assert_not_awaited()
    assert declined["reply"]["source"] == "rules"

    accepted = await conversation.send("I have a cough", consent=True)
    ai.assert_awaited_once()
    assert accepted["reply"]["source"] == "ai"


def _gemini(monkeypatch, handler):
    client = httpx.AsyncClient
    monkeypatch.setattr(
        chat.httpx,
        "AsyncClient",
        lambda **_: client(transport=httpx.MockTransport(handler)),
    )


def _candidate(text, finish="STOP"):
    return {
        "candidates": [
            {"content": {"parts": [{"text": text}]}, "finishReason": finish}
        ]
    }


@pytest.mark.anyio
async def test_the_ai_gets_the_conversation_without_contact_details(monkeypatch):
    sent = []

    def handler(request):
        import json

        sent.append(json.loads(request.content))
        return httpx.Response(200, json=_candidate("Keep resting."))

    _gemini(monkeypatch, handler)
    text = await chat.ai_reply(
        "call me on 01712345678 or me@example.com",
        [_replied("Hello"), _said("fever"), _replied("How long?"), _said("2 days")],
        "routine_review",
        [],
    )
    assert text == "Keep resting."
    contents = sent[0]["contents"]
    assert [turn["role"] for turn in contents] == ["user", "model", "user"]
    assert "systemInstruction" in sent[0]
    assert "01712345678" not in str(contents)
    assert "me@example.com" not in str(contents)


@pytest.mark.anyio
@pytest.mark.parametrize(
    "response",
    [
        httpx.Response(503),
        httpx.Response(200, json={}),
        httpx.Response(200, json=_candidate("Cut off", "MAX_TOKENS")),
        httpx.Response(200, json=_candidate("Take two tablets at night")),
    ],
)
async def test_unusable_ai_replies_fall_back(monkeypatch, response):
    _gemini(monkeypatch, lambda request: response)
    assert await chat.ai_reply("fever", [], "routine_review", []) is None


@pytest.mark.parametrize(
    "text, safe",
    [
        ("Paracetamol 500 mg helps", False),
        ("একটি ট্যাবলেট খান", False),
        ("You probably have dengue", False),
        ("আপনার ডেঙ্গু হয়েছে", False),
        ("80% chance of flu", False),
        ("There is no need to see a doctor", False),
        ("ডাক্তার দেখানোর দরকার নেই", False),
        ("Rest for 2 to 3 hours and drink water.", True),
        ("পর্যাপ্ত পানি পান করুন, ৩ দিনের বেশি জ্বর থাকলে ডাক্তার দেখান।", True),
    ],
)
def test_ai_wording_is_checked(text, safe):
    assert chat.reply_is_safe(text) is safe


def test_messages_are_validated():
    with pytest.raises(ValidationError):
        ChatMessageCreate(message="   ", client_message_id=uuid.uuid4())
    with pytest.raises(ValidationError):
        ChatMessageCreate(message="x" * 2001, client_message_id=uuid.uuid4())


@pytest.mark.parametrize(
    "method, path",
    [
        ("POST", "/messages"),
        ("GET", "/sessions"),
        ("GET", f"/sessions/{uuid.uuid4()}"),
        ("DELETE", "/sessions"),
        ("DELETE", f"/sessions/{uuid.uuid4()}"),
    ],
)
def test_chat_history_needs_a_login(method, path):
    app.dependency_overrides[get_db] = lambda: AsyncMock()
    try:
        response = TestClient(app).request(method, f"/api/v1/ai/chat{path}")
    finally:
        app.dependency_overrides.clear()
    assert response.status_code == 401


def test_chat_routes_read_and_delete_only_the_owners_rows():
    user = SimpleNamespace(id=uuid.uuid4())
    db = AsyncMock()
    db.execute.return_value = _Result([])
    app.dependency_overrides[get_db] = lambda: db
    app.dependency_overrides[get_current_user] = lambda: user
    try:
        client = TestClient(app)
        listed = client.get("/api/v1/ai/chat/sessions")
        missing = client.get(f"/api/v1/ai/chat/sessions/{uuid.uuid4()}")
        not_mine = client.delete(f"/api/v1/ai/chat/sessions/{uuid.uuid4()}")
        cleared = client.delete("/api/v1/ai/chat/sessions")
    finally:
        app.dependency_overrides.clear()

    assert listed.json() == {"sessions": []}
    assert missing.status_code == not_mine.status_code == 404
    assert cleared.status_code == 204
    for call in db.execute.await_args_list:
        assert user.id in call.args[0].compile().params.values()


@pytest.mark.anyio
async def test_chat_is_rate_limited_per_user(monkeypatch):
    monkeypatch.setattr(health_chat, "send_message", AsyncMock(return_value={}))
    payload = ChatMessageCreate(message="hello", client_message_id=uuid.uuid4())
    user = SimpleNamespace(id=uuid.uuid4())
    for _ in range(30):
        await health_chat.post_message(payload, user, AsyncMock())
    with pytest.raises(HTTPException) as error:
        await health_chat.post_message(payload, user, AsyncMock())
    assert error.value.status_code == 429


@pytest.mark.anyio
async def test_deleting_the_account_deletes_its_chats():
    user = SimpleNamespace(
        id=uuid.uuid4(), avatar_url=None, role=SimpleNamespace(name="patient")
    )
    db = AsyncMock()
    await users.delete_me(user, db)
    statements = [str(call.args[0]) for call in db.execute.await_args_list]
    assert any(item.startswith("DELETE FROM chat_sessions") for item in statements)
