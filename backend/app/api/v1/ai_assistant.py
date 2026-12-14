from fastapi import APIRouter, Depends
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.schemas.ai_assistant import HealthChatRequest, HealthChatResponse
from app.services.health_chat_service import answer_health_chat

router = APIRouter(prefix="/ai", tags=["AI health assistant"])


@router.post("/health-chat", response_model=HealthChatResponse)
async def health_chat(
    payload: HealthChatRequest,
    db: AsyncSession = Depends(get_db),
):
    return await answer_health_chat(payload.message, db)
