from fastapi import APIRouter

from app.schemas.triage import TriageRequest, TriageResponse
from app.services.triage_service import assess_symptoms

router = APIRouter(prefix="/ml", tags=["Machine Learning"])


@router.post("/triage", response_model=TriageResponse)
async def triage_symptoms(request: TriageRequest) -> TriageResponse:
    return TriageResponse(**assess_symptoms(request.symptom_text))
