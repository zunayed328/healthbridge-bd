"""Who can help with a blood request, and who should hear about it."""

from sqlalchemy import func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.design_batch2 import BloodRequest, DemoNotification, UserProfile
from app.models.user import User

_GROUPS = {"A+", "A-", "B+", "B-", "AB+", "AB-", "O+", "O-"}
_MAX_NOTICES = 100


def normal_group(value) -> str | None:
    """Profiles hold free text such as "o +"; anything unclear is no match."""
    if not isinstance(value, str):
        return None
    group = "".join(value.split()).upper()
    return group if group in _GROUPS else None


async def blood_group_of(db: AsyncSession, user: User) -> str | None:
    saved = await db.scalar(
        select(UserProfile.blood_group).where(UserProfile.user_id == user.id)
    )
    return normal_group(saved) or normal_group(getattr(user, "blood_group", None))


async def tell_matching_donors(db: AsyncSession, item: BloodRequest) -> None:
    """Notify people who saved the same blood group. The caller commits."""
    group = normal_group(item.blood_group)
    if group is None:
        return

    def is_group(column):
        return func.upper(func.replace(column, " ", "")) == group

    donor_ids = (
        await db.execute(
            select(User.id)
            .outerjoin(UserProfile, UserProfile.user_id == User.id)
            .where(
                or_(is_group(UserProfile.blood_group), is_group(User.blood_group)),
                User.is_active.is_(True),
                User.id != item.user_id,
            )
            .limit(_MAX_NOTICES)
        )
    ).scalars().all()
    for donor_id in donor_ids:
        _notify(
            db,
            donor_id,
            "রক্ত দরকার / Blood needed",
            f"আপনার গ্রুপের ({group}) রক্ত দরকার। রক্তের অনুরোধ পাতায় দেখুন। / "
            f"Your blood group ({group}) is needed. See Blood requests.",
        )


def notify_donor_found(db: AsyncSession, item: BloodRequest) -> None:
    _notify(
        db,
        item.user_id,
        "রক্তদাতা পাওয়া গেছে / Blood donor found",
        "একজন আপনার রক্তের অনুরোধে সাড়া দিয়েছেন। রক্তের অনুরোধ পাতায় ফোন নম্বর আছে। / "
        "Someone answered your blood request. Their phone number is in Blood requests.",
    )


def _notify(db: AsyncSession, user_id, title: str, message: str) -> None:
    db.add(
        DemoNotification(
            user_id=user_id,
            title=title,
            message=message,
            category="blood",
            time_label="just now",
        )
    )
