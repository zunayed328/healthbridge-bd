from fastapi import APIRouter

from app.schemas.triage import TriageRequest, TriageResponse
from app.services.triage_service import assess_symptoms

router = APIRouter(prefix="/ml", tags=["Machine Learning"])


@router.post("/triage", response_model=TriageResponse)
async def triage_symptoms(request: TriageRequest) -> TriageResponse:
    result = assess_symptoms(request.symptom_text)
    result.pop("confidence", None)
    result["data_label"] = "Sample data - not a medical diagnosis"
    return TriageResponse(**result)
