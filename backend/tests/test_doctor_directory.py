"""Registration -> admin review -> patient list -> booking -> doctor's queue."""

import uuid
from types import SimpleNamespace
from unittest.mock import AsyncMock, MagicMock

import pytest
from fastapi import HTTPException
from sqlalchemy.exc import IntegrityError

from app.api.v1.admin import review_doctor_profile
from app.api.v1.demo import AppointmentCreate, create_appointment
from app.api.v1.doctors import update_my_doctor_profile
from app.models.clinical import DoctorAppointment
from app.models.design_batch2 import DemoDoctor, DemoNotification
from app.schemas.clinical import DoctorProfileReview, DoctorProfileUpdate
from app.services import doctor_directory as directory


def _profile(status="admin_approved", bmdc="A-55555", **changes):
    values = dict(
        id=uuid.uuid4(),
        user_id=uuid.uuid4(),
        verification_status=status,
        bmdc_registration_number=bmdc,
        specialty="Cardiology",
        qualifications="MBBS",
        chamber_address="Mirpur Chamber",
        experience_years=9,
        consultation_fee=700,
        latitude=23.8,
        longitude=90.4,
        available_time_slots=[],
    )
    return SimpleNamespace(**{**values, **changes})


def _listing(name, profile_id=None, distance=10, latitude=None, longitude=None):
    return DemoDoctor(
        id=uuid.uuid4(),
        name=name,
        specialty="General",
        hospital="Hospital",
        experience_years=3,
        rating=0 if profile_id else 45,
        fee=500,
        distance_km=0 if profile_id else distance,
        available=True,
        doctor_profile_id=profile_id,
        latitude=latitude,
        longitude=longitude,
        is_listed=True,
    )


def _db(scalar=None):
    db = AsyncMock()
    db.add = MagicMock()
    db.scalar.return_value = scalar
    return db


def _added(db, kind):
    return [c.args[0] for c in db.add.call_args_list if isinstance(c.args[0], kind)]


@pytest.mark.anyio
async def test_approval_creates_a_listing_with_the_doctors_own_details():
    db, profile = _db(), _profile()

    listing = await directory.sync_doctor_listing(db, profile, "Dr. Real")

    assert _added(db, DemoDoctor) == [listing]
    assert listing.doctor_profile_id == profile.id
    assert (listing.name, listing.specialty, listing.hospital, listing.fee) == (
        "Dr. Real",
        "Cardiology",
        "Mirpur Chamber",
        700,
    )
    assert listing.is_listed is True


@pytest.mark.anyio
@pytest.mark.parametrize(
    "profile",
    [
        _profile(status="pending_admin_review"),
        _profile(status="rejected"),
        _profile(bmdc="NOT-PROVIDED-x"),
        _profile(bmdc="A-78432"),
    ],
)
async def test_a_doctor_without_a_real_approval_is_never_listed(profile):
    db = _db()
    assert await directory.sync_doctor_listing(db, profile, "Dr. X") is None
    db.add.assert_not_called()

    existing = _listing("Dr. X", profile.id)
    await directory.sync_doctor_listing(_db(existing), profile, "Dr. X")
    assert existing.is_listed is False


@pytest.mark.anyio
async def test_real_doctors_come_before_nearer_sample_doctors():
    far = _listing("Dr. Far", uuid.uuid4(), latitude=24.5, longitude=90.4)
    near = _listing("Dr. Near", uuid.uuid4(), latitude=23.81, longitude=90.4)
    unknown = _listing("Dr. Unknown", uuid.uuid4())
    sample = _listing("Sample doctor", distance=1)
    db = _db()
    db.execute.return_value = MagicMock(
        scalars=lambda: MagicMock(all=lambda: [sample, unknown, far, near])
    )

    result = await directory.list_doctors(db, 23.8, 90.4)

    assert [item["name"] for item in result] == [
        "Dr. Near",
        "Dr. Far",
        "Dr. Unknown",
        "Sample doctor",
    ]
    assert result[2]["distance_km"] is None
    assert result[0]["rating"] is None
    assert result[0]["is_verified"] is True
    assert result[3]["is_verified"] is False
    assert "Sample data" in result[3]["data_label"]


@pytest.mark.anyio
async def test_saving_after_a_rejection_asks_for_a_new_review():
    profile = _profile(status="rejected")
    user = SimpleNamespace(
        id=profile.user_id, full_name="Dr. Real", role=SimpleNamespace(name="doctor")
    )
    db = _db()
    db.scalar.side_effect = [profile, None]

    response = await update_my_doctor_profile(
        DoctorProfileUpdate(consultation_fee=800), user, db
    )

    assert response["verification_status"] == "pending_admin_review"
    assert response["is_verified"] is False


@pytest.mark.anyio
async def test_doctors_own_times_replace_the_usual_ones():
    profile = _profile(available_time_slots=["6:00 PM", "9:00 AM", "9:00 AM"])
    db = _db()
    db.get.return_value = profile
    doctor = _listing("Dr. Real", profile.id)

    assert await directory.bookable_times(db, doctor) == ["9:00 AM", "6:00 PM"]

    profile.available_time_slots = []
    assert await directory.bookable_times(db, doctor) == list(directory.DEFAULT_TIMES)


@pytest.mark.anyio
async def test_booking_a_real_doctor_reaches_the_doctor():
    profile = _profile()
    doctor = _listing("Dr. Real", profile.id)
    patient = SimpleNamespace(
        id=uuid.uuid4(), full_name="Rahim", email="r@example.com"
    )
    slot = SimpleNamespace(is_booked=False)
    db = _db()
    db.get.side_effect = lambda model, _id, **_: (
        doctor if model is DemoDoctor else profile
    )
    db.execute.return_value = SimpleNamespace(scalar_one_or_none=lambda: slot)

    await create_appointment(
        AppointmentCreate(
            doctor_id=str(doctor.id),
            date="2026-12-30",
            time="10:30 AM",
            consultation_type="video",
        ),
        patient,
        db,
    )

    (queued,) = _added(db, DoctorAppointment)
    assert queued.doctor_profile_id == profile.id
    assert queued.patient_id == patient.id
    assert queued.consultation_type == "video"
    assert {n.user_id for n in _added(db, DemoNotification)} == {
        patient.id,
        profile.user_id,
    }


@pytest.mark.anyio
async def test_a_hidden_doctor_cannot_be_booked():
    doctor = _listing("Dr. Hidden", uuid.uuid4())
    doctor.is_listed = False
    db = _db()
    db.get.return_value = doctor
    with pytest.raises(HTTPException) as error:
        await create_appointment(
            AppointmentCreate(
                doctor_id=str(doctor.id),
                date="2026-12-30",
                time="10:30 AM",
                consultation_type="video",
            ),
            SimpleNamespace(id=uuid.uuid4()),
            db,
        )
    assert error.value.status_code == 404


@pytest.mark.anyio
async def test_doctor_cancelling_frees_the_slot_and_tells_the_patient():
    booking = SimpleNamespace(
        id=uuid.uuid4(),
        user_id=uuid.uuid4(),
        doctor_id=uuid.uuid4(),
        date="2026-12-30",
        time="10:30 AM",
        status="upcoming",
    )
    slot = SimpleNamespace(is_booked=True)
    db = _db()
    db.get.return_value = booking
    db.execute.return_value = SimpleNamespace(scalar_one_or_none=lambda: slot)

    await directory.update_patient_booking(
        db, SimpleNamespace(booking_id=booking.id, status="cancelled")
    )

    assert booking.status == "cancelled"
    assert slot.is_booked is False
    (message,) = _added(db, DemoNotification)
    assert message.user_id == booking.user_id


@pytest.mark.anyio
async def test_sample_appointments_do_not_touch_any_patient():
    db = _db()
    await directory.update_patient_booking(
        db, SimpleNamespace(booking_id=None, status="cancelled")
    )
    db.get.assert_not_awaited()


@pytest.mark.anyio
async def test_a_number_another_doctor_uses_gives_a_clear_error(monkeypatch):
    """The listing sync flushes first, so the clash surfaces there."""
    monkeypatch.setattr(
        "app.api.v1.doctors.sync_doctor_listing",
        AsyncMock(side_effect=IntegrityError("insert", {}, Exception("unique"))),
    )
    db = _db()
    db.scalar.side_effect = [_profile(status="pending_admin_review"), None]
    user = SimpleNamespace(
        id=uuid.uuid4(), full_name="Dr", role=SimpleNamespace(name="doctor")
    )
    with pytest.raises(HTTPException) as error:
        await update_my_doctor_profile(
            DoctorProfileUpdate(bmdc_registration_number="B-1"), user, db
        )
    assert error.value.status_code == 409
    db.rollback.assert_awaited()


@pytest.mark.parametrize(
    ("reason", "bengali", "english"),
    [
        (None, "জমা দিন।", "again."),
        ("তথ্য অসম্পূর্ণ / Details are incomplete", "কারণ: তথ্য অসম্পূর্ণ।", "Reason: Details are incomplete."),
        ("Wrong number / name.", "কারণ: Wrong number/name।", "Reason: Wrong number/name."),
    ],
)
def test_a_rejection_reason_is_in_both_languages(reason, bengali, english):
    halves = directory.rejection_message(reason).split(" / ")
    assert len(halves) == 2
    assert halves[0].endswith(bengali)
    assert halves[1].endswith(english)


@pytest.mark.anyio
async def test_the_admins_reason_reaches_the_doctor():
    profile = _profile(status="pending_admin_review", user=None)
    db = _db()
    db.get.return_value = profile

    await review_doctor_profile(
        str(profile.id),
        DoctorProfileReview(verification_status="rejected", reason="Number not found"),
        db,
    )

    assert profile.verification_status == "rejected"
    notice = _added(db, DemoNotification)[0]
    assert notice.title == directory.REJECTED_TITLE
    assert "Reason: Number not found." in notice.message
    db.scalar.return_value = notice.message
    assert await directory.last_rejection_message(db, profile) == notice.message
    profile.verification_status = "admin_approved"
    assert await directory.last_rejection_message(db, profile) is None
