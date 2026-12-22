from fastapi import APIRouter, Depends

from app.core.rate_limit import ai_requests, limit_by_ip
from app.schemas.triage import TriageRequest, TriageResponse
from app.services.triage_service import assess_symptoms

router = APIRouter(prefix="/ml", tags=["Machine Learning"])


@router.post(
    "/triage",
    response_model=TriageResponse,
    dependencies=[Depends(limit_by_ip(ai_requests))],
)
async def triage_symptoms(request: TriageRequest) -> TriageResponse:
    result = assess_symptoms(request.symptom_text)
    result.pop("confidence", None)
    result["data_label"] = "Sample data - not a medical diagnosis"
    return TriageResponse(**result)
