from typing import List

from pydantic import BaseModel, Field


class TriageRequest(BaseModel):
    symptom_text: str = Field(..., min_length=2, max_length=2000)


class TriageResponse(BaseModel):
    triage_category: str
    status_label: str
    recommended_specialty: str
    red_flags: List[str]
    action: str
    confidence: float
    safety_override: bool
    disclaimer: str
