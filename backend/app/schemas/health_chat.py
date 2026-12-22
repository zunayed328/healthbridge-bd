import uuid
from typing import Literal

from pydantic import BaseModel, Field, field_validator


class ChatMessageCreate(BaseModel):
    message: str = Field(min_length=1, max_length=2000)
    # Created once per message by the app, and reused when it retries.
    client_message_id: uuid.UUID
    session_id: uuid.UUID | None = None
    # Without consent the text never leaves this service.
    ai_consent: bool = False

    @field_validator("message")
    @classmethod
    def message_has_text(cls, value: str) -> str:
        value = value.replace("\x00", "").strip()
        if not value:
            raise ValueError("বার্তা লিখুন / Enter a message")
        return value


class FirstAidCard(BaseModel):
    id: str
    title_bn: str
    title_en: str
    steps_bn: list[str]
    steps_en: list[str]
    warning_bn: str | None = None
    warning_en: str | None = None
    emergency: bool = False


class ChatMessageResponse(BaseModel):
    id: str
    role: Literal["user", "assistant"]
    text: str
    triage_category: str
    emergency: bool
    created_at: str | None = None
    # "ai" was written by Gemini, "rules" by the fixed safety text.
    source: Literal["ai", "rules"] | None = None
    first_aid_cards: list[FirstAidCard] = []
    quick_replies: list[str] = []
    matched_medicines: list[dict] = []
    matched_doctors: list[dict] = []


class ChatSessionSummary(BaseModel):
    id: str
    title: str
    language: str
    highest_triage: str
    last_message_at: str | None = None


class ChatTurnResponse(BaseModel):
    session: ChatSessionSummary
    reply: ChatMessageResponse
    disclaimer: str
    data_label: str


class ChatSessionList(BaseModel):
    sessions: list[ChatSessionSummary]


class ChatSessionDetail(BaseModel):
    session: ChatSessionSummary
    messages: list[ChatMessageResponse]
    disclaimer: str
