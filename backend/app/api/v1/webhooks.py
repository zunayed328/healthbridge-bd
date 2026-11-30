from fastapi import APIRouter, Depends
from fastapi.responses import PlainTextResponse
from sqlalchemy import or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.models.medicine import MedicineCatalog, PharmacyInventory
from app.models.owner_features import MockWhatsAppCommand
from app.models.pharmacy import Pharmacy
from app.schemas.whatsapp import MockWhatsAppRequest

router = APIRouter(prefix="/webhooks", tags=["Mock Webhooks"])
DEMO_SUFFIX = "\n[Mock demo - sample data]"


def _help_reply() -> str:
    return (
        "ওষুধের নাম লিখুন। উদাহরণ: napa বা napa in\n"
        "Send a medicine name. Example: napa or napa in"
        + DEMO_SUFFIX
    )


async def _save_owner_command(
    db: AsyncSession,
    sender: str,
    command: str,
    reply: str,
) -> None:
    normalized_sender = sender.strip()
    phone_digits = normalized_sender.lstrip("+")
    if len(phone_digits) < 8 or not phone_digits.isdigit():
        return
    pharmacy = (
        await db.execute(
            select(Pharmacy).where(
                Pharmacy.phone == normalized_sender,
                Pharmacy.owner_id.is_not(None),
            )
        )
    ).scalar_one_or_none()
    if pharmacy is None:
        return
    db.add(
        MockWhatsAppCommand(
            pharmacy_id=pharmacy.id,
            command=command,
            reply=reply,
        )
    )
    await db.commit()


@router.post("/whatsapp/mock", response_class=PlainTextResponse)
async def mock_whatsapp_webhook(
    request: MockWhatsAppRequest,
    db: AsyncSession = Depends(get_db),
) -> str:
    query_text = request.text.strip()
    if not query_text:
        return _help_reply()

    medicine_query = query_text
    if medicine_query.lower().endswith(" in"):
        medicine_query = medicine_query[:-3].strip()
    if not medicine_query:
        return _help_reply()

    search = f"%{medicine_query}%"
    medicine = (
        await db.execute(
            select(MedicineCatalog).where(
                MedicineCatalog.is_active.is_(True),
                or_(
                    MedicineCatalog.brand_name.ilike(search),
                    MedicineCatalog.generic_name.ilike(search),
                ),
            )
        )
    ).scalars().first()
    if medicine is None:
        reply = (
            f"ওষুধটি পাওয়া যায়নি / Medicine not found: {medicine_query}"
            + DEMO_SUFFIX
        )
        await _save_owner_command(db, request.from_, query_text, reply)
        return reply

    rows = (
        await db.execute(
            select(Pharmacy, PharmacyInventory)
            .join(
                PharmacyInventory,
                PharmacyInventory.pharmacy_id == Pharmacy.id,
            )
            .where(
                PharmacyInventory.medicine_id == medicine.id,
                Pharmacy.is_active.is_(True),
            )
            .order_by(Pharmacy.name.asc())
        )
    ).all()
    if not rows:
        return (
            f"{medicine.brand_name}: কোনো স্টক রেকর্ড নেই / "
            "No stock records found"
            + DEMO_SUFFIX
        )

    lines = [
        f"{medicine.brand_name} availability / প্রাপ্যতা:",
    ]
    for pharmacy, inventory in rows:
        lines.append(
            f"- {pharmacy.name}: {inventory.stock_status.replace('_', ' ')}"
        )
    reply = "\n".join(lines) + DEMO_SUFFIX
    await _save_owner_command(db, request.from_, query_text, reply)
    return reply
