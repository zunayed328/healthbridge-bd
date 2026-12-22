import uuid

from fastapi import APIRouter, Depends, Response, status
from sqlalchemy import delete, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.dependencies import get_current_user
from app.core.rate_limit import ai_requests
from app.models.chat import ChatMessage, ChatSession
from app.models.user import User
from app.schemas.health_chat import (
    ChatMessageCreate,
    ChatSessionDetail,
    ChatSessionList,
    ChatTurnResponse,
)
from app.services.chat_conversation import (
    DISCLAIMER,
    message_payload,
    owned_session,
    send_message,
    session_payload,
)

router = APIRouter(prefix="/ai/chat", tags=["AI health chat"])


@router.post("/messages", response_model=ChatTurnResponse)
async def post_message(
    payload: ChatMessageCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    ai_requests.hit(f"chat:{current_user.id}")
    return await send_message(payload, current_user, db)


@router.get("/sessions", response_model=ChatSessionList)
async def list_sessions(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    sessions = (
        await db.execute(
            select(ChatSession)
            .where(ChatSession.user_id == current_user.id)
            .order_by(ChatSession.last_message_at.desc())
            .limit(50)
        )
    ).scalars().all()
    return {"sessions": [session_payload(session) for session in sessions]}


@router.get("/sessions/{session_id}", response_model=ChatSessionDetail)
async def get_session(
    session_id: uuid.UUID,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    session = await owned_session(db, current_user, session_id)
    messages = (
        await db.execute(
            select(ChatMessage)
            .where(ChatMessage.session_id == session.id)
            .order_by(ChatMessage.created_at.desc())
            .limit(200)
        )
    ).scalars().all()
    return {
        "session": session_payload(session),
        "messages": [message_payload(item) for item in reversed(messages)],
        "disclaimer": DISCLAIMER,
    }


@router.delete("/sessions/{session_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_session(
    session_id: uuid.UUID,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    session = await owned_session(db, current_user, session_id)
    # The database removes the messages with their session.
    await db.execute(delete(ChatSession).where(ChatSession.id == session.id))
    await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.delete("/sessions", status_code=status.HTTP_204_NO_CONTENT)
async def delete_all_sessions(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    await db.execute(
        delete(ChatSession).where(ChatSession.user_id == current_user.id)
    )
    await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)
