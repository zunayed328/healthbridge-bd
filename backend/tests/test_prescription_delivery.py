"""A prescription reaches the patient it was written for, and nobody else.

The real queries run on an in-memory database, so a missing filter fails here.
"""

import uuid
from datetime import datetime, timedelta, timezone

import pytest
from fastapi import HTTPException
from sqlalchemy import create_engine, select
from sqlalchemy.orm import Session

from app.api.v1.clinical import issue_clinical_prescription
from app.api.v1.prescriptions import (
    get_my_prescriptions,
    get_prescription_nearby_stock,
)
from app.models.clinical import (
    DoctorAppointment,
    DoctorProfile,
    Prescription,
    PrescriptionItem,
)
from app.models.design_batch2 import Appointment, DemoDoctor, DemoNotification
from app.models.medicine import MedicineCatalog
from app.models.user import Role, User
from app.schemas.clinical import (
    ClinicalPrescriptionCreate,
    ClinicalPrescriptionItemCreate,
)


@pytest.fixture
def anyio_backend():
    return "asyncio"


class _AsyncSession:
    """The async calls the endpoints use, on top of a normal session."""

    def __init__(self, session):
        self.session = session
        self.add = session.add

    def __getattr__(self, name):
        async def call(*args, **kwargs):
            return getattr(self.session, name)(*args, **kwargs)

        return call


@pytest.fixture
def db():
    engine = create_engine("sqlite://")
    models = (
        Role, User, DoctorProfile, DemoDoctor, Appointment, DoctorAppointment,
        MedicineCatalog, Prescription, PrescriptionItem, DemoNotification,
    )
    User.metadata.create_all(engine, tables=[model.__table__ for model in models])
    with Session(engine, expire_on_commit=False) as session:
        yield _AsyncSession(session)
    engine.dispose()


def _user(db, role, name):
    user = User(
        id=uuid.uuid4(),
        full_name=name,
        email=f"{uuid.uuid4().hex}@example.com",
        role=role,
        is_active=True,
    )
    db.add(user)
    return user


@pytest.fixture
def people(db):
    doctor_role, patient_role = Role(name="doctor"), Role(name="patient")
    doctor = _user(db, doctor_role, "Doctor A")
    other_doctor = _user(db, doctor_role, "Doctor D")
    patient_b = _user(db, patient_role, "Patient B")
    patient_c = _user(db, patient_role, "Patient C")
    for index, user in enumerate((doctor, other_doctor)):
        db.add(
            DoctorProfile(
                id=uuid.uuid4(),
                user=user,
                bmdc_registration_number=f"T-{index}",
                specialty="General",
                qualifications="MBBS",
                experience_years=5,
                consultation_fee=500,
                chamber_address="Test chamber",
                verification_status="admin_approved",
            )
        )
    db.add(
        MedicineCatalog(
            id=uuid.uuid4(), brand_name="Napa", generic_name="Paracetamol",
            is_active=True,
        )
    )
    db.session.commit()
    return doctor, other_doctor, patient_b, patient_c


def _rx(patient, **changes):
    values = dict(
        patient_id=patient.id,
        diagnosis="Viral fever",
        advice="Rest well",
        items=[
            ClinicalPrescriptionItemCreate(
                medicine_name="Napa",
                dosage_schedule="1+0+1",
                duration_days=7,
                meal_timing="খাবারের পর · After meal",
                instructions="With water",
            )
        ],
    )
    return ClinicalPrescriptionCreate(**{**values, **changes})


@pytest.mark.anyio
async def test_prescription_reaches_patient_b_and_not_patient_c(db, people):
    doctor, other_doctor, patient_b, patient_c = people

    issued = await issue_clinical_prescription(_rx(patient_b), doctor, db)

    saved = db.session.scalars(select(Prescription)).one()
    assert saved.patient_id == patient_b.id
    assert saved.doctor.user_id == doctor.id

    mine = (await get_my_prescriptions(patient_b, db))["prescriptions"]
    assert [item["id"] for item in mine] == [issued["id"]]
    assert mine[0]["doctor_name"] == "Doctor A"
    assert (mine[0]["diagnosis"], mine[0]["advice"]) == ("Viral fever", "Rest well")
    assert mine[0]["created_at"]
    medicine = mine[0]["items"][0]
    assert (medicine["brand_name"], medicine["dosage_schedule"]) == ("Napa", "1+0+1")
    assert medicine["duration_days"] == 7
    assert medicine["instructions"] == "খাবারের পর · After meal · With water"

    assert (await get_my_prescriptions(patient_c, db))["prescriptions"] == []
    assert (await get_my_prescriptions(other_doctor, db))["prescriptions"] == []
    with pytest.raises(HTTPException) as error:
        await get_prescription_nearby_stock(saved.id, 23.8, 90.4, 10, patient_c, db)
    assert error.value.status_code == 404


@pytest.mark.anyio
async def test_only_the_patient_is_notified_without_the_diagnosis(db, people):
    doctor, _, patient_b, _ = people

    await issue_clinical_prescription(_rx(patient_b), doctor, db)

    notice = db.session.scalars(select(DemoNotification)).one()
    assert notice.user_id == patient_b.id
    assert notice.category == "prescription"
    assert "Doctor A" in notice.message and "fever" not in notice.message


@pytest.mark.anyio
async def test_the_newest_prescription_comes_first(db, people):
    doctor, _, patient_b, _ = people
    old = await issue_clinical_prescription(_rx(patient_b), doctor, db)
    row = db.session.get(Prescription, uuid.UUID(old["id"]))
    row.created_at = datetime.now(timezone.utc) - timedelta(days=1)
    db.session.commit()

    new = await issue_clinical_prescription(_rx(patient_b), doctor, db)

    mine = (await get_my_prescriptions(patient_b, db))["prescriptions"]
    assert [item["id"] for item in mine] == [new["id"], old["id"]]


@pytest.mark.anyio
async def test_prescribing_completes_the_booking_of_the_patient(db, people):
    doctor, _, patient_b, _ = people
    listing = DemoDoctor(
        id=uuid.uuid4(), name="Doctor A", specialty="General", hospital="H",
        experience_years=5, fee=500, distance_km=0,
    )
    booking = Appointment(
        id=uuid.uuid4(), user_id=patient_b.id, doctor_id=listing.id,
        date="2026-12-24", time="10:00 AM", status="upcoming",
        consultation_type="video", fee=500,
    )
    profile = db.session.scalar(
        select(DoctorProfile).where(DoctorProfile.user_id == doctor.id)
    )
    visit = DoctorAppointment(
        id=uuid.uuid4(), doctor_profile_id=profile.id, patient_id=patient_b.id,
        booking_id=booking.id, patient_name="Patient B",
        patient_age_gender="", chief_complaint="Booked in the app",
        appointment_date="2026-12-24", time_slot="10:00 AM",
        consultation_type="video", status="confirmed",
    )
    db.session.add(listing)
    db.session.flush()
    db.session.add(booking)
    db.session.flush()
    db.session.add(visit)
    db.session.commit()

    await issue_clinical_prescription(
        _rx(patient_b, appointment_id=visit.id), doctor, db
    )

    assert (visit.status, booking.status) == ("completed", "completed")
