import logging
import re
from typing import Any

import httpx
from fastapi import HTTPException
from sqlalchemy import or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.models.design_batch2 import DemoDoctor
from app.models.medicine import MedicineCatalog
from app.services.triage_service import (
    _rule_assessment,
    contains_term,
    home_first_aid_guidance,
    normalize_text,
)

logger = logging.getLogger(__name__)

DISCLAIMER = "এটি ডাক্তারের বিকল্প নয়। This is not a substitute for a doctor."

_URGENT_TERMS = (
    "তীব্র ব্যথা",
    "খুব বেশি জ্বর",
    "শ্বাসকষ্ট",
    "severe pain",
    "persistent fever",
    "high fever",
    "difficulty breathing",
    "pregnant",
    "গর্ভবতী",
    "শিশুর বয়স ৩ মাস",
)

_STOP_WORDS = {
    "and", "are", "the", "what", "which", "same", "medicine", "বাংলা",
    "কি", "কী", "হলে", "কেমন", "করব", "করবো", "আমার", "জন্য", "হয়",
    "হয়", "বলুন", "please", "about", "with", "for", "does",
}


def _triage(message: str) -> tuple[str, bool, str | None]:
    normalized = normalize_text(message)
    emergency = _rule_assessment(message)
    if emergency:
        return "emergency", True, emergency["action"]
    if contains_term(normalized, _URGENT_TERMS):
        return "urgent", False, (
            "Arrange prompt clinical assessment today; if breathing worsens or "
            "the person becomes confused or unresponsive, call 999."
        )
    symptom_terms = (
        "জ্বর", "ব্যথা", "কাশি", "সর্দি", "গলা ব্যথা", "অ্যাসিডিটি", "গ্যাস",
        "গ্যাস্ট্রিক", "অম্বল", "মাথাব্যথা", "মাথা ব্যথা", "পানিশূন্যতা",
        "বমি", "ডায়রিয়া", "ডায়রিয়া", "দুর্বলতা",
        "fever", "pain", "cough", "cold", "sore throat", "acidity", "gas",
        "heartburn", "headache", "dehydration", "vomit", "diarrhea", "symptom",
    )
    if contains_term(normalized, symptom_terms):
        return "routine_review", False, (
            "A clinician can assess persistent or worsening symptoms. "
            "Share when they started and how severe they are."
        )
    return "general_information", False, None


async def _find_medicines(message: str, db: AsyncSession) -> list[MedicineCatalog]:
    tokens = [
        token for token in re.findall(r"[\w\u0980-\u09FF]+", message.casefold())
        if len(token) >= 3 and token not in _STOP_WORDS
    ][:10]
    if not tokens:
        return []
    search_conditions = []
    for token in tokens:
        pattern = f"%{token}%"
        search_conditions.extend(
            (
                MedicineCatalog.brand_name.ilike(pattern),
                MedicineCatalog.generic_name.ilike(pattern),
            )
        )
    rows = (
        await db.execute(
            select(MedicineCatalog)
            .where(
                MedicineCatalog.is_active.is_(True),
                or_(*search_conditions),
            )
            .order_by(MedicineCatalog.brand_name.asc())
            .limit(30)
        )
    ).scalars().all()
    normalized = message.casefold()
    return [
        medicine for medicine in rows
        if medicine.brand_name.casefold() in normalized
        or medicine.generic_name.casefold() in normalized
    ][:8]


def _medicine_payload(medicine: MedicineCatalog) -> dict[str, Any]:
    return {
        "id": str(medicine.id),
        "brand_name": medicine.brand_name,
        "generic_name": medicine.generic_name,
        "dosage_form": medicine.dosage_form,
        "manufacturer": medicine.manufacturer,
        "mrp": float(medicine.mrp) if medicine.mrp is not None else None,
        "requires_prescription": medicine.requires_prescription,
        "data_label": medicine.data_label,
    }


async def _find_doctors(
    specialty: str | None,
    db: AsyncSession,
) -> list[dict[str, Any]]:
    query = select(DemoDoctor).where(DemoDoctor.is_listed.is_(True))
    if specialty:
        choices = [
            item.strip()
            for item in specialty.split("/")
            if item.strip()
        ]
        query = query.where(
            or_(*(DemoDoctor.specialty.ilike(f"%{item}%") for item in choices))
        )
    doctors = (await db.execute(query.order_by(DemoDoctor.doctor_profile_id.is_(None), DemoDoctor.fee.asc()).limit(3))).scalars().all()
    return [
        {
            "id": str(doctor.id),
            "name": doctor.name,
            "specialty": doctor.specialty,
            "hospital": doctor.hospital,
            "consultation_fee": doctor.fee,
            "data_label": (
                "Sample data"
                if getattr(doctor, "doctor_profile_id", None) is None
                else "Reviewed by a HealthBridge admin"
            ),
        }
        for doctor in doctors
    ]


def _fallback_answer(
    message: str,
    triage_category: str,
    emergency: bool,
    matched_medicines: list[dict],
) -> str:
    bengali = any("\u0980" <= character <= "\u09ff" for character in message)
    if emergency:
        if bengali:
            return (
                "আপনার বার্তায় জরুরি বিপদের লক্ষণ থাকতে পারে। এখনই ৯৯৯-এ কল করুন "
                "বা নিকটস্থ জরুরি বিভাগে যান; অনলাইনে উত্তরের জন্য অপেক্ষা করবেন না।"
            )
        return (
            "Your message may describe an emergency warning sign. Call 999 or "
            "go to the nearest emergency department now; do not wait for an online reply."
        )
    if matched_medicines:
        names = ", ".join(item["brand_name"] for item in matched_medicines[:4])
        if bengali:
            return (
                f"ক্যাটালগে {names} নামে তথ্য মিলেছে। এটি কেবল তথ্যসূত্র—"
                "ডোজ শুরু/পরিবর্তন করবেন না; প্রেসক্রিপশন, প্যাকেটের নির্দেশনা "
                "বা ফার্মাসিস্টের পরামর্শ অনুসরণ করুন।"
            )
        return (
            f"The catalog matched {names}. This is reference information only; "
            "do not start or change a dose based on this chat. Follow the prescription, "
            "product leaflet, or a pharmacist's advice."
        )
    if triage_category == "urgent":
        guidance = home_first_aid_guidance(message)
        if bengali:
            steps = "\n".join(f"• {step}" for step in guidance["bn"])
            return (
                "লক্ষণগুলোর জন্য আজই চিকিৎসকের মূল্যায়ন নেওয়া প্রয়োজন; "
                "অবস্থা খারাপ হলে ৯৯৯-এ কল করুন।\n\n"
                f"প্রাথমিক চিকিৎসা ও করণীয়:\n{steps}"
            )
        steps = "\n".join(f"• {step}" for step in guidance["en"])
        return (
            "These symptoms may need prompt clinical assessment. Contact a clinician "
            "today; call 999 if the condition worsens.\n\n"
            f"Pre-doctor home care & first aid:\n{steps}"
        )
    if triage_category == "routine_review":
        guidance = home_first_aid_guidance(message)
        if bengali:
            steps = "\n".join(f"• {step}" for step in guidance["bn"])
            return (
                "আমি রোগ নির্ণয় করতে পারি না। লক্ষণ স্থায়ী বা বাড়লে চিকিৎসকের "
                "পরামর্শ নিন; কখন শুরু হয়েছে ও কতটা তীব্র তা জানান।\n\n"
                f"প্রাথমিক চিকিৎসা ও করণীয়:\n{steps}"
            )
        steps = "\n".join(f"• {step}" for step in guidance["en"])
        return (
            "I cannot diagnose. Seek clinical advice if symptoms persist or worsen, "
            "and note when they began and how severe they are.\n\n"
            f"Pre-doctor home care & first aid:\n{steps}"
        )
    if bengali:
        return (
            "আমি সাধারণ তথ্য দিতে পারি, কিন্তু রোগ নির্ণয় বা ব্যক্তিগত প্রেসক্রিপশন "
            "দিতে পারি না। ওষুধের ব্যবহার ও পার্শ্বপ্রতিক্রিয়ার জন্য প্যাকেটের "
            "লিফলেট বা ফার্মাসিস্ট/চিকিৎসকের পরামর্শ নিন।"
        )
    return (
        "I can provide general information, but cannot diagnose or prescribe. "
        "For medicine use or side effects, check the package leaflet or ask a "
        "pharmacist or clinician."
    )


async def _gemini_answer(
    message: str,
    medicines: list[dict],
    triage_category: str,
) -> str:
    prompt = (
        "You are a bilingual health-information assistant for Bangladesh. "
        "Reply in the user's language. Do not diagnose, prescribe, calculate doses, "
        "recommend starting/stopping medicines, or claim a clinician/pharmacy is verified. "
        "For medication questions, explain only the supplied catalog facts and advise "
        "the user to follow a prescriber or leaflet. For non-emergency symptoms (such as "
        "fever, cold, acidity, mild headache, dehydration), provide practical, safe "
        "pre-doctor home care & first-aid steps (প্রাথমিক চিকিৎসা ও করণীয়: hydration, "
        "rest, lukewarm sponging, light diet, and red-flag warnings) alongside doctor "
        "consultation advice. Never give disease probabilities. Emergency category "
        "cannot be downgraded. If uncertain, say so. "
        f"Rule-based safety category: {triage_category}.\n"
        f"Catalog matches: {medicines}\n"
        f"User message: {message}"
    )
    try:
        async with httpx.AsyncClient(timeout=8) as client:
            response = await client.post(
                "https://generativelanguage.googleapis.com/v1beta/"
                f"models/{settings.GEMINI_MODEL}:generateContent",
                headers={"x-goog-api-key": settings.GEMINI_API_KEY},
                json={
                    "contents": [{"parts": [{"text": prompt}]}],
                    "generationConfig": {"temperature": 0.2, "maxOutputTokens": 600},
                },
            )
        response.raise_for_status()
        data = response.json()
    except (httpx.HTTPError, ValueError) as error:
        raise HTTPException(
            status_code=503,
            detail="Gemini health-chat service is unavailable",
        ) from error
    try:
        answer = data["candidates"][0]["content"]["parts"][0]["text"].strip()
    except (KeyError, IndexError, TypeError) as error:
        raise HTTPException(
            status_code=502,
            detail="Gemini returned an incomplete health-chat response",
        ) from error
    if not answer:
        raise HTTPException(
            status_code=502,
            detail="Gemini returned an empty health-chat response",
        )
    return answer


async def answer_health_chat(message: str, db: AsyncSession) -> dict:
    triage_category, emergency, action = _triage(message)
    matched_medicine_rows = await _find_medicines(message, db)
    matched_medicines = [
        _medicine_payload(medicine) for medicine in matched_medicine_rows
    ]
    rules = _rule_assessment(message)
    specialty = rules.get("recommended_specialty")
    if triage_category == "urgent":
        specialty = "General Medicine"
    matched_doctors = await _find_doctors(specialty, db)

    if emergency:
        answer = _fallback_answer(
            message, triage_category, emergency, matched_medicines
        )
    elif settings.GEMINI_API_KEY:
        try:
            answer = await _gemini_answer(
                message, matched_medicines, triage_category
            )
        except HTTPException as error:
            # The rule-based answer is still useful when the AI service is down.
            logger.warning("Health chat used its fallback: %s", error.detail)
            answer = _fallback_answer(
                message, triage_category, emergency, matched_medicines
            )
    else:
        answer = _fallback_answer(
            message, triage_category, emergency, matched_medicines
        )
    if action and not emergency:
        answer = f"{answer}\n\n{action}"
    return {
        "answer": answer,
        "triage_category": triage_category,
        "emergency": emergency,
        "matched_medicines": matched_medicines,
        "matched_doctors": matched_doctors,
        "disclaimer": DISCLAIMER,
        "data_label": "Medicine and doctor suggestions include catalog/sample data.",
    }
