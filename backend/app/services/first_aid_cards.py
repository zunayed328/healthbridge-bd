"""First-aid cards shown in the health chat.

General public first-aid advice only: no diagnosis, no medicine and no dose.
"""

from app.services.triage_service import home_first_aid_guidance

_HOME_TOPICS = (
    ("fever", "জ্বর ও গায়ে ব্যথা", "Fever and body ache"),
    ("cough", "সর্দি, কাশি ও গলা ব্যথা", "Cold, cough and sore throat"),
    ("acidity", "অ্যাসিডিটি ও গ্যাস", "Acidity and gas"),
    ("headache", "মাথাব্যথা ও দুর্বলতা", "Headache and tiredness"),
    ("diarrhea", "ডায়রিয়া, বমি ও পানিশূন্যতা", "Diarrhoea, vomiting and dehydration"),
)

_EMERGENCY_CARDS = {
    "Chest Pain": (
        "chest_pain",
        "বুকে ব্যথা: ৯৯৯ আসা পর্যন্ত",
        "Chest pain: until help arrives",
        [
            "৯৯৯-এ কল করুন। নিজে গাড়ি চালাবেন না।",
            "বসে বা হেলান দিয়ে বিশ্রাম নিন, হাঁটাচলা করবেন না।",
            "আঁটসাঁট কাপড় ঢিলা করুন এবং কাউকে পাশে রাখুন।",
            "সাড়া না দিলে ও শ্বাস না নিলে ৯৯৯-এর নির্দেশমতো বুকে চাপ (CPR) শুরু করুন।",
        ],
        [
            "Call 999. Do not drive yourself.",
            "Sit down or lean back and rest. Do not walk around.",
            "Loosen tight clothing and keep someone with you.",
            "If the person does not respond and is not breathing, start chest compressions (CPR) as 999 directs.",
        ],
    ),
    "Breathing difficulty": (
        "breathing",
        "শ্বাসকষ্ট: ৯৯৯ আসা পর্যন্ত",
        "Breathing difficulty: until help arrives",
        [
            "৯৯৯-এ কল করুন।",
            "সোজা হয়ে বসান, শোয়াবেন না। আঁটসাঁট কাপড় ঢিলা করুন।",
            "ঘরে বাতাস চলাচলের ব্যবস্থা করুন এবং ভিড় কমান।",
            "শ্বাস বন্ধ হলে ৯৯৯-এর নির্দেশমতো CPR শুরু করুন।",
        ],
        [
            "Call 999.",
            "Help the person sit upright, not lie flat. Loosen tight clothing.",
            "Let fresh air in and keep people back.",
            "If breathing stops, start CPR as 999 directs.",
        ],
    ),
    "Loss of consciousness or breathing emergency": (
        "unconscious",
        "অজ্ঞান, খিঁচুনি বা বিদ্যুৎস্পৃষ্ট হলে",
        "Collapse, seizure or electric shock",
        [
            "৯৯৯-এ কল করুন। বিদ্যুৎস্পৃষ্ট হলে আগে মেইন সুইচ বন্ধ করুন, তার আগে ছোঁবেন না।",
            "শ্বাস নিচ্ছে কি না দেখুন। শ্বাস নিলে এক পাশে কাত করে শোয়ান।",
            "শ্বাস না নিলে ৯৯৯-এর নির্দেশমতো CPR শুরু করুন।",
            "খিঁচুনির সময় চেপে ধরবেন না এবং মুখে কিছু দেবেন না।",
        ],
        [
            "Call 999. For electric shock, switch off the mains first and do not touch the person before that.",
            "Check breathing. If breathing, roll the person onto their side.",
            "If not breathing, start CPR as 999 directs.",
            "During a seizure do not hold the person down or put anything in the mouth.",
        ],
    ),
    "Possible stroke or severe bleeding": (
        "stroke_bleeding",
        "স্ট্রোকের লক্ষণ বা বেশি রক্তপাত",
        "Signs of stroke or heavy bleeding",
        [
            "৯৯৯-এ কল করুন। লক্ষণ কখন শুরু হয়েছে সেই সময় লিখে রাখুন।",
            "রক্ত পড়লে পরিষ্কার কাপড় দিয়ে জোরে চেপে ধরে রাখুন, বারবার তুলে দেখবেন না।",
            "মুখ বেঁকে গেলে, হাত-পা অবশ হলে বা রক্ত বমি হলে খাবার বা পানি দেবেন না।",
            "এক পাশে কাত করে শোয়ান এবং একা রাখবেন না।",
        ],
        [
            "Call 999. Write down the time the signs started.",
            "For bleeding, press hard with a clean cloth and keep pressing. Do not keep lifting it to look.",
            "With a drooping face, weak limbs or vomited blood, give no food or drink.",
            "Lay the person on their side and do not leave them alone.",
        ],
    ),
    "Possible poisoning, overdose or snake bite": (
        "poisoning",
        "বিষক্রিয়া বা সাপের কামড়",
        "Poisoning or snake bite",
        [
            "৯৯৯-এ কল করুন বা সরাসরি হাসপাতালে নিন।",
            "বিষ খেলে বমি করাবেন না। বোতল বা প্যাকেট সাথে নিন।",
            "সাপে কামড়ালে আক্রান্ত অঙ্গ স্থির রাখুন এবং আংটি বা চুড়ি খুলে ফেলুন।",
            "সাপের কামড়ে কাটবেন না, চুষবেন না, শক্ত বাঁধন দেবেন না, ওঝার কাছে সময় নষ্ট করবেন না।",
        ],
        [
            "Call 999 or go straight to a hospital.",
            "For swallowed poison, do not make the person vomit. Take the bottle or packet with you.",
            "For a snake bite, keep the limb still and remove rings or bangles.",
            "Do not cut or suck the bite, do not tie it tightly, and do not lose time with a traditional healer.",
        ],
    ),
    "Possible severe allergic reaction": (
        "allergy",
        "তীব্র অ্যালার্জি",
        "Severe allergic reaction",
        [
            "৯৯৯-এ কল করুন।",
            "শ্বাসকষ্ট হলে সোজা করে বসান, মাথা ঘুরলে শুইয়ে দিন।",
            "যে খাবার বা জিনিসে সমস্যা হয়েছে তা সরিয়ে ফেলুন।",
            "একা রাখবেন না, অবস্থা দ্রুত খারাপ হতে পারে।",
        ],
        [
            "Call 999.",
            "Sit the person up if breathing is hard; lay them down if they feel faint.",
            "Remove the food or item that caused the reaction.",
            "Do not leave them alone. It can get worse quickly.",
        ],
    ),
    "Risk of self-harm": (
        "self_harm",
        "আপনি একা নন",
        "You are not alone",
        [
            "এখনই ৯৯৯-এ কল করুন বা কাছের জরুরি বিভাগে যান।",
            "একা থাকবেন না। বিশ্বাস করেন এমন কাউকে এখনই ফোন করুন বা পাশে ডাকুন।",
            "ক্ষতি হতে পারে এমন জিনিস থেকে দূরে থাকুন বা কাউকে সরিয়ে রাখতে বলুন।",
        ],
        [
            "Call 999 now or go to the nearest emergency department.",
            "Do not stay alone. Phone someone you trust, or ask them to come to you, now.",
            "Move away from anything that could hurt you, or ask someone to take it away.",
        ],
    ),
    "Bleeding during pregnancy": (
        "pregnancy_bleeding",
        "গর্ভাবস্থায় রক্তপাত",
        "Bleeding during pregnancy",
        [
            "৯৯৯-এ কল করুন বা এখনই হাসপাতালে যান।",
            "বাঁ পাশে কাত হয়ে শুয়ে থাকুন, ভারী কাজ করবেন না।",
            "কতটা রক্ত যাচ্ছে তা বোঝাতে প্যাড ব্যবহার করুন ও সাথে রাখুন।",
        ],
        [
            "Call 999 or go to a hospital now.",
            "Lie on your left side and do not do heavy work.",
            "Use a pad so the hospital can judge the bleeding, and keep it with you.",
        ],
    ),
}
_EMERGENCY_CARDS["Possible heart attack"] = _EMERGENCY_CARDS["Chest Pain"]


def emergency_cards(red_flags: list[str]) -> list[dict]:
    cards: dict[str, dict] = {}
    for flag in red_flags:
        card = _EMERGENCY_CARDS.get(flag)
        if card is None:
            continue
        card_id, title_bn, title_en, steps_bn, steps_en = card
        cards[card_id] = {
            "id": card_id,
            "title_bn": title_bn,
            "title_en": title_en,
            "steps_bn": steps_bn,
            "steps_en": steps_en,
            "warning_bn": None,
            "warning_en": None,
            "emergency": True,
        }
    return list(cards.values())


def home_care_cards(text: str) -> list[dict]:
    """One card per topic that the shared home-care rules find in the text."""
    found = set(home_first_aid_guidance(text)["en"])
    cards = []
    for topic, title_bn, title_en in _HOME_TOPICS:
        steps = home_first_aid_guidance(topic)
        if not found.issuperset(steps["en"]):
            continue
        cards.append(
            {
                "id": topic,
                "title_bn": title_bn,
                "title_en": title_en,
                # The shared guidance ends each topic with its red-flag line.
                "steps_bn": steps["bn"][:-1],
                "steps_en": steps["en"][:-1],
                "warning_bn": steps["bn"][-1],
                "warning_en": steps["en"][-1],
                "emergency": False,
            }
        )
    return cards[:3]
