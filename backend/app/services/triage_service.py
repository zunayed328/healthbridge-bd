import json
from functools import lru_cache
from pathlib import Path
from typing import Any, Dict, List

from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.linear_model import LogisticRegression

LABELS = ["emergency", "urgent", "routine", "self_care", "insufficient"]
DISCLAIMER = (
    "This is safety-oriented triage guidance, not a diagnosis. "
    "বাংলা: এটি রোগ নির্ণয় নয়—জরুরি লক্ষণ থাকলে এখনই চিকিৎসা নিন।"
)


def _dataset_path() -> Path:
    relative_path = Path("ml") / "datasets" / "bengali_triage" / "examples.json"
    for root in Path(__file__).resolve().parents:
        candidate = root / relative_path
        if candidate.is_file():
            return candidate
    raise FileNotFoundError(
        f"Required triage dataset was not found at {relative_path}"
    )


@lru_cache(maxsize=1)
def _load_model():
    dataset_path = _dataset_path()
    with open(dataset_path, encoding="utf-8") as file:
        examples = json.load(file)

    texts = [item["text"] for item in examples]
    labels = [item["label"] for item in examples]
    vectorizer = TfidfVectorizer(
        analyzer="char_wb",
        ngram_range=(2, 4),
        max_features=5000,
        sublinear_tf=True,
    )
    features = vectorizer.fit_transform(texts)
    model = LogisticRegression(
        max_iter=1000,
        class_weight="balanced",
        random_state=42,
    )
    model.fit(features, labels)
    return vectorizer, model


def home_first_aid_guidance(text: str) -> Dict[str, List[str]]:
    """Return safe, non-diagnostic pre-doctor home care & first-aid steps."""
    normalized = text.casefold()
    bn_steps: List[str] = []
    en_steps: List[str] = []

    if any(
        term in normalized
        for term in ("জ্বর", "fever", "গায়ে ব্যথা", "গায়ের ব্যথা", "body ache", "chills")
    ):
        bn_steps.extend(
            [
                "পর্যাপ্ত বিশ্রাম নিন এবং প্রচুর পানি, স্যুপ বা খাবার স্যালাইন (ORS) পান করুন।",
                "তাপমাত্রা কমাতে কুসুম গরম পানিতে কাপড় ভিজিয়ে শরীর মুছে দিন (স্পঞ্জিং) এবং হালকা সুতির পোশাক পরুন।",
                "লাল সতর্কতা: ৩ দিনের বেশি জ্বর, খুব বেশি জ্বর, শ্বাসকষ্ট বা খিঁচুনি হলে দ্রুত ডাক্তার দেখান।",
            ]
        )
        en_steps.extend(
            [
                "Rest well and drink plenty of fluids such as water, warm soup, or ORS.",
                "Do gentle lukewarm sponging and wear light, breathable cotton clothing.",
                "Red flag: see a doctor promptly if fever lasts over 3 days, spikes very high, or comes with breathing trouble or confusion.",
            ]
        )

    if any(
        term in normalized
        for term in ("সর্দি", "কাশি", "গলা ব্যথা", "নাক বন্ধ", "cold", "cough", "sore throat", "flu")
    ):
        bn_steps.extend(
            [
                "কুসুম গরম পানি বা আদা-চা পান করুন এবং লবণ-মিশ্রিত গরম পানিতে গারগল করুন।",
                "নাক বন্ধ থাকলে নিরাপদ দূরত্বে গরম পানির ভাপ (steam inhalation) নিতে পারেন এবং ধুলাবালি ও ঠান্ডা পানীয় এড়িয়ে চলুন।",
                "লাল সতর্কতা: শ্বাসকষ্ট, বুকে ব্যথা বা এক সপ্তাহের বেশি কাশি থাকলে চিকিৎসকের পরামর্শ নিন।",
            ]
        )
        en_steps.extend(
            [
                "Drink warm fluids and gargle gently with warm salt water to soothe throat irritation.",
                "Try safe warm steam inhalation for nasal congestion, get adequate rest, and avoid dust or cold drinks.",
                "Red flag: seek medical care if you develop shortness of breath, chest pain, or a cough lasting over a week.",
            ]
        )

    if any(
        term in normalized
        for term in (
            "অ্যাসিডিটি",
            "গ্যাস",
            "গ্যাস্ট্রিক",
            "বুক জ্বালা",
            "অম্বল",
            "পেট জ্বালা",
            "acidity",
            "gas",
            "gastric",
            "heartburn",
            "indigestion",
        )
    ):
        bn_steps.extend(
            [
                "একসাথে বেশি না খেয়ে অল্প অল্প করে সহজপাচ্য খাবার খান এবং পর্যাপ্ত পানি পান করুন।",
                "ঝাল, অতিরিক্ত তেল-ভাজাপোড়া ও ক্যাফেইন এড়িয়ে চলুন; খাওয়ার পরপরই অন্তত ২ থেকে ৩ ঘণ্টা শুয়ে পড়বেন না।",
                "লাল সতর্কতা: তীব্র বুকে ব্যথা, ঘাম, শ্বাসকষ্ট বা কালো পায়খানা হলে জরুরি চিকিৎসা নিন (999)।",
            ]
        )
        en_steps.extend(
            [
                "Eat smaller, lighter meals, stay hydrated, and avoid spicy, oily foods or caffeine.",
                "Stay upright for 2 to 3 hours after eating rather than lying down right away.",
                "Red flag: seek emergency care (999) if burning comes with chest pressure, sweating, breathing trouble, or black stools.",
            ]
        )

    if any(
        term in normalized
        for term in ("মাথা ব্যথা", "মাথাব্যথা", "headache", "migraine", "দুর্বলতা", "fatigue")
    ):
        bn_steps.extend(
            [
                "শান্ত ও কম আলোর ঘরে বিশ্রাম নিন এবং মোবাইল/কম্পিউটার স্ক্রিন থেকে বিরতি নিন।",
                "পানিশূন্যতা কমাতে পর্যাপ্ত পানি পান করুন এবং কপালে ঠান্ডা বা আরামদায়ক ভেজা পট্টি রাখুন।",
                "লাল সতর্কতা: হঠাৎ তীব্র মাথাব্যথা, ঘাড় শক্ত হওয়া, দৃষ্টি ঝাপসা বা কথা জড়িয়ে গেলে দ্রুত হাসপাতালে যান।",
            ]
        )
        en_steps.extend(
            [
                "Rest in a quiet, dimly lit room and take a break from bright screens.",
                "Drink water regularly to prevent dehydration and place a cool compress on your forehead.",
                "Red flag: seek urgent care if headache is sudden and severe, or occurs with neck stiffness, blurred vision, or slurred speech.",
            ]
        )

    if any(
        term in normalized
        for term in (
            "পানিশূন্যতা",
            "ডায়রিয়া",
            "ডায়রিয়া",
            "পাতলা পায়খানা",
            "বমি",
            "dehydration",
            "diarrhea",
            "vomit",
            "loose motion",
        )
    ):
        bn_steps.extend(
            [
                "প্রতিবার পাতলা পায়খানা বা বমির পর নিয়ম অনুযায়ী খাবার স্যালাইন (ORS), ডাবের পানি বা বিশুদ্ধ পানি অল্প অল্প করে বারবার পান করুন।",
                "সহজপাচ্য খাবার (যেমন জাউভাত, কলা) খান এবং তৈলাক্ত, ঝাল ও দুগ্ধজাত খাবার সাময়িক এড়িয়ে চলুন।",
                "লাল সতর্কতা: প্রস্রাব কমে যাওয়া, অতিরিক্ত দুর্বলতা, পায়খানায় রক্ত বা ক্রমাগত বমি হলে দ্রুত চিকিৎসকের কাছে যান।",
            ]
        )
        en_steps.extend(
            [
                "Sip Oral Rehydration Solution (ORS), coconut water, or clean water frequently in small amounts.",
                "Choose bland, easy-to-digest foods (soft rice, banana) and temporarily avoid oily or spicy meals.",
                "Red flag: seek prompt medical attention if you notice reduced urination, severe weakness, blood in stool, or persistent vomiting.",
            ]
        )

    if not bn_steps:
        bn_steps = [
            "পর্যাপ্ত বিশ্রাম নিন ও নিয়মিত বিশুদ্ধ পানি পান করে শরীর আর্দ্র রাখুন।",
            "সহজপাচ্য ও পুষ্টিকর খাবার খান এবং লক্ষণ কখন শুরু হয়েছে ও কী অবস্থায় বাড়ছে তা লিখে রাখুন।",
            "লাল সতর্কতা: লক্ষণ বাড়লে, তীব্র ব্যথা বা শ্বাসকষ্ট দেখা দিলে দেরি না করে ডাক্তার দেখান বা ৯৯৯-এ কল করুন।",
        ]
        en_steps = [
            "Get adequate rest and stay well hydrated with clean water.",
            "Eat light, balanced meals and keep a brief note of when symptoms started and whether they worsen.",
            "Red flag: consult a doctor promptly—or call 999—if symptoms worsen or breathing difficulty/severe pain appears.",
        ]

    combined = [f"{bn} ({en})" for bn, en in zip(bn_steps, en_steps)]
    return {"bn": bn_steps, "en": en_steps, "combined": combined}


def _rule_assessment(text: str) -> Dict[str, Any]:
    normalized = text.lower()
    rules = [
        (
            (
                ("বুকে" in normalized or "বুক" in normalized or "chest" in normalized)
                and (
                    "শ্বাস" in normalized
                    or "শ্বাসকষ্ট" in normalized
                    or "শ্বাস নিতে কষ্ট" in normalized
                    or "breath" in normalized
                    or "dyspnea" in normalized
                )
            ),
            ["Chest Pain", "Dyspnea"],
            "Cardiologist / Emergency Medicine",
            "Call 999 or go to the nearest emergency room immediately.",
        ),
        (
            any(
                term in normalized
                for term in (
                    "অজ্ঞান",
                    "শ্বাস নিচ্ছে না",
                    "শ্বাস বন্ধ",
                    "খিঁচুনি",
                    "বিদ্যুৎ স্পর্শ",
                    "ডুবে",
                    "not breathing",
                    "unconscious",
                    "seizure",
                )
            ),
            ["Loss of consciousness or breathing emergency"],
            "Emergency Medicine",
            "Call 999 or go to the nearest emergency room immediately.",
        ),
        (
            any(
                term in normalized
                for term in (
                    "রক্ত পড়ছে",
                    "রক্তক্ষরণ",
                    "মুখ বেঁকে",
                    "হাত পা অবশ",
                    "stroke",
                    "severe bleeding",
                )
            ),
            ["Possible stroke or severe bleeding"],
            "Emergency Medicine",
            "Call 999 or go to the nearest emergency room immediately.",
        ),
    ]

    for matched, red_flags, specialty, action in rules:
        if matched:
            return {
                "triage_category": "emergency",
                "red_flags": red_flags,
                "recommended_specialty": specialty,
                "action": action,
                "confidence": 1.0,
                "safety_override": True,
            }
    return {}


def assess_symptoms(symptom_text: str) -> Dict[str, Any]:
    rule_result = _rule_assessment(symptom_text)
    if rule_result:
        return {
            **rule_result,
            "status_label": "🚨 EMERGENCY — Life-threatening warning",
            "home_care": [],
            "disclaimer": DISCLAIMER,
        }

    vectorizer, model = _load_model()
    probabilities = model.predict_proba(vectorizer.transform([symptom_text]))[0]
    prediction_index = probabilities.argmax()
    category = str(model.classes_[prediction_index])
    confidence = float(probabilities[prediction_index])
    category_details = {
        "urgent": (
            "General Medicine / Emergency Medicine",
            ["Symptoms need prompt clinical review"],
            "Arrange a same-day medical assessment; follow safe hydration & rest meanwhile.",
        ),
        "routine": (
            "General Medicine",
            [],
            "Follow safe home care steps below and book a routine doctor appointment if symptoms persist.",
        ),
        "self_care": (
            "General Medicine",
            [],
            "Follow safe home care steps below, monitor symptoms, and consult a doctor if they worsen.",
        ),
        "insufficient": (
            "General Medicine",
            [],
            "Describe when symptoms started, their severity, and any red flags.",
        ),
    }
    specialty, red_flags, action = category_details.get(
        category, category_details["insufficient"]
    )
    guidance = home_first_aid_guidance(symptom_text)
    return {
        "triage_category": category,
        "status_label": category.upper(),
        "recommended_specialty": specialty,
        "red_flags": red_flags,
        "action": action,
        "home_care": guidance["combined"],
        "confidence": round(confidence, 4),
        "safety_override": False,
        "disclaimer": DISCLAIMER,
    }
