"""The list of doctors that patients can find and book.

`demo_doctors` holds the three sample doctors and one linked entry for every
real doctor an admin has approved. Booking, slots, payments, reviews, search
and the chat all use that table, so a linked entry works everywhere at once.
"""

import re
import uuid
from datetime import datetime

from sqlalchemy import select, update
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import joinedload

from app.core.geo import haversine_km
from app.models.clinical import DoctorAppointment, DoctorProfile
from app.models.design_batch2 import Appointment, DemoDoctor, DemoNotification
from app.models.owner_features import DoctorSlot

# Earlier builds gave every new doctor this invented registration number together
# with an automatic approval. Those rows must not count as reviewed.
LEGACY_PLACEHOLDER_BMDC = "A-78432"
UNSET_BMDC_PREFIX = "NOT-PROVIDED-"
NOT_PROVIDED = "Not provided"
REJECTED_TITLE = "প্রোফাইল সংশোধন প্রয়োজন / Profile needs changes"
DEFAULT_TIMES = ("10:30 AM", "12:00 PM", "4:30 PM", "7:00 PM")
_MAX_TIME_LENGTH = 20
_BENGALI = re.compile("[\u0980-\u09ff]")


def has_real_registration_number(profile: DoctorProfile) -> bool:
    number = (getattr(profile, "bmdc_registration_number", None) or "").strip()
    return bool(number) and not number.startswith(
        (LEGACY_PLACEHOLDER_BMDC, UNSET_BMDC_PREFIX)
    )


def doctor_is_approved(profile: DoctorProfile) -> bool:
    return (
        profile.verification_status == "admin_approved"
        and has_real_registration_number(profile)
    )


def rejection_message(reason: str | None) -> str:
    """The note a doctor gets, with the reason in both language halves."""
    text = " ".join((reason or "").split()).rstrip(".।")
    parts = [part.strip() for part in text.split(" / ")]
    if (
        len(parts) == 2
        and _BENGALI.search(parts[0])
        and parts[1]
        and not _BENGALI.search(parts[1])
    ):
        bengali, english = parts
    else:
        # A typed slash must not look like the divider between the languages.
        bengali = english = text.replace(" / ", "/")
    return (
        "তথ্য ঠিক করে আবার জমা দিন।"
        + (f" কারণ: {bengali}।" if bengali else "")
        + " / Please correct your details and submit them again."
        + (f" Reason: {english}." if english else "")
    )


async def last_rejection_message(
    db: AsyncSession, profile: DoctorProfile
) -> str | None:
    """What the admin wrote when sending this profile back."""
    if profile.verification_status != "rejected":
        return None
    return await db.scalar(
        select(DemoNotification.message)
        .where(
            DemoNotification.user_id == profile.user_id,
            DemoNotification.title == REJECTED_TITLE,
        )
        .order_by(DemoNotification.created_at.desc())
        .limit(1)
    )


def _shown(value: str | None) -> str:
    text = (value or "").strip()
    return "" if text == NOT_PROVIDED else text


async def listing_for(
    db: AsyncSession, profile_id: uuid.UUID
) -> DemoDoctor | None:
    return await db.scalar(
        select(DemoDoctor).where(DemoDoctor.doctor_profile_id == profile_id)
    )


async def sync_doctor_listing(
    db: AsyncSession, profile: DoctorProfile, full_name: str | None
) -> DemoDoctor | None:
    """Make the patient list match this profile. The caller commits."""
    listing = await listing_for(db, profile.id)
    if not doctor_is_approved(profile):
        if listing is not None:
            listing.is_listed = False
        return listing
    if listing is None:
        listing = DemoDoctor(
            id=uuid.uuid4(), doctor_profile_id=profile.id, rating=0, distance_km=0
        )
        db.add(listing)
    listing.name = ((full_name or "").strip() or "Doctor")[:255]
    listing.specialty = _shown(profile.specialty)[:100]
    listing.hospital = _shown(profile.chamber_address)[:255]
    listing.experience_years = profile.experience_years or 0
    listing.fee = profile.consultation_fee or 0
    listing.latitude = profile.latitude
    listing.longitude = profile.longitude
    listing.available = True
    listing.is_listed = True
    return listing


async def sync_all_approved_doctors(db: AsyncSession) -> int:
    """List doctors who were approved before the list knew about them."""
    profiles = (
        await db.execute(
            select(DoctorProfile)
            .options(joinedload(DoctorProfile.user))
            .where(DoctorProfile.verification_status == "admin_approved")
        )
    ).scalars().all()
    count = 0
    for profile in profiles:
        if not profile.user or not profile.user.is_active:
            continue
        listing = await sync_doctor_listing(db, profile, profile.user.full_name)
        count += int(listing is not None and bool(listing.is_listed))
    await db.commit()
    return count


async def set_doctor_listed(db: AsyncSession, user, *, listed: bool) -> None:
    """Hide a suspended doctor from patients, or show them again."""
    profile = await db.scalar(
        select(DoctorProfile).where(DoctorProfile.user_id == user.id)
    )
    if profile is None:
        return
    if listed:
        await sync_doctor_listing(db, profile, user.full_name)
        return
    listing = await listing_for(db, profile.id)
    if listing is not None:
        listing.is_listed = False


async def hide_doctor_listing(db: AsyncSession, user_id: uuid.UUID) -> None:
    """Used when a doctor deletes the account; old bookings keep their row."""
    await db.execute(
        update(DemoDoctor)
        .where(
            DemoDoctor.doctor_profile_id.in_(
                select(DoctorProfile.id).where(DoctorProfile.user_id == user_id)
            )
        )
        .values(
            name="Former doctor",
            hospital="",
            is_listed=False,
            available=False,
            latitude=None,
            longitude=None,
        )
    )


def doctor_payload(
    item: DemoDoctor,
    latitude: float | None = None,
    longitude: float | None = None,
) -> dict:
    registered = getattr(item, "doctor_profile_id", None) is not None
    doctor_latitude = getattr(item, "latitude", None)
    doctor_longitude = getattr(item, "longitude", None)
    # A real doctor has no invented distance or rating.
    distance = None if registered else item.distance_km / 10
    if (
        latitude is not None
        and longitude is not None
        and doctor_latitude is not None
        and doctor_longitude is not None
    ):
        distance = haversine_km(
            latitude, longitude, doctor_latitude, doctor_longitude
        )
    return {
        "id": str(item.id),
        "name": item.name,
        "specialty": item.specialty,
        "hospital": item.hospital,
        "experience_years": item.experience_years,
        "rating": item.rating / 10 if item.rating else None,
        "fee": item.fee,
        "distance_km": distance,
        "available": item.available,
        "latitude": doctor_latitude,
        "longitude": doctor_longitude,
        "is_verified": registered,
        "source": "registered" if registered else "sample",
        "data_label": (
            "Reviewed by a HealthBridge admin"
            if registered
            else "নমুনা ডেটা · Sample data"
        ),
    }


async def list_doctors(
    db: AsyncSession,
    latitude: float | None = None,
    longitude: float | None = None,
) -> list[dict]:
    """Real doctors first, then the samples; the nearest first in each group."""
    items = (
        await db.execute(
            select(DemoDoctor)
            .where(DemoDoctor.is_listed.is_(True))
            .order_by(DemoDoctor.distance_km)
        )
    ).scalars().all()
    payloads = [doctor_payload(item, latitude, longitude) for item in items]
    payloads.sort(
        key=lambda item: (
            not item["is_verified"],
            item["distance_km"] is None,
            item["distance_km"] or 0,
        )
    )
    return payloads


def _time_order(value: str) -> tuple:
    try:
        return (0, datetime.strptime(value.strip().upper(), "%I:%M %p").time(), value)
    except ValueError:
        return (1, None, value)


async def bookable_times(db: AsyncSession, doctor: DemoDoctor) -> list[str]:
    """The doctor's own times, or the usual ones if none were entered."""
    times: list[str] = []
    if getattr(doctor, "doctor_profile_id", None) is not None:
        profile = await db.get(DoctorProfile, doctor.doctor_profile_id)
        for value in (profile.available_time_slots if profile else None) or []:
            time = str(value).strip()
            if time and len(time) <= _MAX_TIME_LENGTH and time not in times:
                times.append(time)
    known = [t for t in times if _time_order(t)[0] == 0]
    other = [t for t in times if _time_order(t)[0] == 1]
    return sorted(known, key=_time_order) + other or list(DEFAULT_TIMES)


async def add_booking_to_queue(
    db: AsyncSession, doctor: DemoDoctor, booking: Appointment, patient
) -> None:
    """Show a patient's booking in the real doctor's own workspace."""
    if getattr(doctor, "doctor_profile_id", None) is None:
        return
    profile = await db.get(DoctorProfile, doctor.doctor_profile_id)
    if profile is None:
        return
    video = booking.consultation_type.strip().lower() in ("video", "ভিডিও")
    db.add(
        DoctorAppointment(
            id=uuid.uuid4(),
            doctor_profile_id=profile.id,
            booking_id=booking.id,
            patient_id=patient.id,
            patient_name=(patient.full_name or "Patient")[:255],
            patient_email=patient.email,
            chief_complaint="Booked in the app",
            appointment_date=booking.date,
            time_slot=booking.time,
            consultation_type="video" if video else "in_person",
            status="pending",
        )
    )
    notify(
        db,
        profile.user_id,
        "নতুন অ্যাপয়েন্টমেন্ট / New appointment",
        f"{booking.date}, {booking.time} এ একজন রোগী বুক করেছেন। / "
        f"A patient booked {booking.date}, {booking.time}.",
        "appointment",
    )


async def cancel_in_queue(db: AsyncSession, booking_id: uuid.UUID) -> None:
    await db.execute(
        update(DoctorAppointment)
        .where(DoctorAppointment.booking_id == booking_id)
        .values(status="cancelled")
    )


async def free_slot(db: AsyncSession, booking: Appointment) -> None:
    slot = (
        await db.execute(
            select(DoctorSlot).where(
                DoctorSlot.doctor_id == booking.doctor_id,
                DoctorSlot.day == booking.date,
                DoctorSlot.time == booking.time,
            )
        )
    ).scalar_one_or_none()
    if slot is not None:
        slot.is_booked = False


async def update_patient_booking(
    db: AsyncSession, appointment: DoctorAppointment
) -> None:
    """Carry the doctor's decision over to the patient's own appointment."""
    booking_id = getattr(appointment, "booking_id", None)
    if booking_id is None:
        return
    booking = await db.get(Appointment, booking_id, with_for_update=True)
    if booking is None or booking.status == "cancelled":
        return
    when = f"{booking.date}, {booking.time}"
    if appointment.status == "cancelled":
        booking.status = "cancelled"
        await free_slot(db, booking)
        title = "অ্যাপয়েন্টমেন্ট বাতিল হয়েছে / Appointment cancelled"
        message = (
            f"ডাক্তার {when} এর অ্যাপয়েন্টমেন্ট বাতিল করেছেন। / "
            f"The doctor cancelled the appointment on {when}."
        )
    elif appointment.status == "confirmed":
        title = "অ্যাপয়েন্টমেন্ট নিশ্চিত / Appointment confirmed"
        message = (
            f"ডাক্তার {when} এর অ্যাপয়েন্টমেন্ট নিশ্চিত করেছেন। / "
            f"The doctor confirmed the appointment on {when}."
        )
    elif appointment.status == "completed":
        booking.status = "completed"
        return
    else:
        return
    notify(db, booking.user_id, title, message, "appointment")


def notify_new_prescription(
    db: AsyncSession, patient_id: uuid.UUID, doctor_name: str | None
) -> None:
    """Tell the patient. The diagnosis stays inside the prescription."""
    name = (doctor_name or "").strip()
    notify(
        db,
        patient_id,
        "নতুন ই-প্রেসক্রিপশন / New e-prescription",
        f"নতুন ই-প্রেসক্রিপশন দিয়েছেন: {name or 'আপনার ডাক্তার'}। / "
        f"New e-prescription from {name or 'your doctor'}.",
        "prescription",
    )


def notify(
    db: AsyncSession, user_id: uuid.UUID, title: str, message: str, category: str
) -> None:
    db.add(
        DemoNotification(
            user_id=user_id,
            title=title,
            message=message,
            category=category,
            time_label="just now",
        )
    )
