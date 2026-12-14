from pydantic import BaseModel, Field


class HealthChatRequest(BaseModel):
    message: str = Field(min_length=2, max_length=4000)


class HealthChatResponse(BaseModel):
    answer: str
    triage_category: str
    emergency: bool
    matched_medicines: list[dict]
    matched_doctors: list[dict]
    disclaimer: str
    data_label: str
