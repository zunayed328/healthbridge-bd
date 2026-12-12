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
        category = rule_result["triage_category"]
        return {
            **rule_result,
            "status_label": "🚨 EMERGENCY — Life-threatening warning",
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
            "Arrange a same-day medical assessment.",
        ),
        "routine": (
            "General Medicine",
            [],
            "Book a routine doctor appointment.",
        ),
        "self_care": (
            "General Medicine",
            [],
            "Monitor symptoms and seek care if they worsen.",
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
    return {
        "triage_category": category,
        "status_label": category.upper(),
        "recommended_specialty": specialty,
        "red_flags": red_flags,
        "action": action,
        "confidence": round(confidence, 4),
        "safety_override": False,
        "disclaimer": DISCLAIMER,
    }
