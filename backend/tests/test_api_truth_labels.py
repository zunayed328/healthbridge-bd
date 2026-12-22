from datetime import datetime, timezone
import sys
import uuid
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import AsyncMock, Mock

import pytest
from fastapi.testclient import TestClient

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.main import app
from app.api.v1.medicines import (
    get_medicine_alternatives,
    get_medicine,
    get_medicines,
    search_medicines,
)
from app.api.v1.inventory import update_pharmacy_inventory
from app.api.v1.ml import triage_symptoms
from app.api.v1.pharmacies import find_nearby_pharmacies
from app.api.v1.demo import (
    AppointmentCreate,
    DemoPaymentCreate,
    create_appointment,
    create_demo_payment,
    create_order,
    doctors,
    list_records,
    list_orders,
)
from app.schemas.triage import TriageRequest
from app.schemas.inventory import InventoryUpdateRequest, StockStatus


@pytest.mark.parametrize(
    ("method", "path"),
    [
        ("GET", "/api/v1/admin/stats"),
        ("GET", "/api/v1/admin/suspicious-reports"),
        (
            "POST",
            "/api/v1/admin/reports/11111111-1111-1111-1111-111111111111/confirm",
        ),
        (
            "POST",
            "/api/v1/admin/reports/11111111-1111-1111-1111-111111111111/dismiss",
        ),
    ],
)
def test_admin_endpoints_require_login(method, path):
    response = TestClient(app).request(method, path)

    assert response.status_code == 401


def test_health_returns_only_ok_status():
    response = TestClient(app).get("/health")

    assert response.status_code == 200
    assert response.json() == {"status": "ok"}


@pytest.mark.anyio
async def test_startup_runs_initial_seeders(monkeypatch):
    from app import main
    from app.core import database, seeder

    db = AsyncMock()
    session = AsyncMock()
    session.__aenter__.return_value = db
    monkeypatch.setattr(database, "AsyncSessionLocal", lambda: session)
    seed_initial_data = AsyncMock()
    monkeypatch.setattr(seeder, "seed_initial_data", seed_initial_data)

    await main.startup_event()

    seed_initial_data.assert_awaited_once_with(db)


@pytest.mark.anyio
async def test_initial_seeder_runs_each_idempotent_seed_function(monkeypatch):
    from app.core import bulk_medicine_importer, design_seeder
    from app.core import inventory_seeder, pharmacy_seeder, seeder
    from app.services import doctor_directory

    db = AsyncMock()
    seed_functions = {
        "roles": AsyncMock(),
        "medicines": AsyncMock(),
        "pharmacies": AsyncMock(),
        "inventory": AsyncMock(),
        "doctors": AsyncMock(),
        "approved_doctors": AsyncMock(),
    }
    monkeypatch.setattr(seeder, "seed_roles", seed_functions["roles"])
    monkeypatch.setattr(
        bulk_medicine_importer,
        "import_medicines",
        seed_functions["medicines"],
    )
    monkeypatch.setattr(
        pharmacy_seeder,
        "seed_pharmacies",
        seed_functions["pharmacies"],
    )
    monkeypatch.setattr(
        inventory_seeder,
        "seed_inventory",
        seed_functions["inventory"],
    )
    monkeypatch.setattr(
        design_seeder,
        "seed_design_batch2",
        seed_functions["doctors"],
    )
    monkeypatch.setattr(
        doctor_directory,
        "sync_all_approved_doctors",
        seed_functions["approved_doctors"],
    )

    await seeder.seed_initial_data(db)

    for name, seed_function in seed_functions.items():
        if name == "medicines":
            seed_function.assert_awaited_once_with(
                db,
                bulk_medicine_importer.DATA_DIR,
            )
        else:
            seed_function.assert_awaited_once_with(db)


@pytest.mark.anyio
async def test_role_seeder_creates_roles_without_users():
    from app.core.seeder import seed_roles
    from app.models.user import Role, User

    db = AsyncMock()
    db.add = Mock()
    db.execute = AsyncMock(
        return_value=SimpleNamespace(scalar_one_or_none=lambda: None)
    )

    await seed_roles(db)

    created = [call.args[0] for call in db.add.call_args_list]
    assert len(created) == 4
    assert all(isinstance(item, Role) for item in created)
    assert not any(isinstance(item, User) for item in created)


class _ScalarResult:
    def __init__(self, value=None, values=None):
        self.value = value
        self.values = values or []

    def all(self):
        return self.values

    def scalars(self):
        return self

    def scalar(self):
        return self.value

    def scalar_one_or_none(self):
        return self.value


class _MappingResult:
    def __init__(self, rows):
        self.rows = rows

    def mappings(self):
        return self

    def all(self):
        return self.rows


@pytest.mark.anyio
async def test_medicine_list_returns_paginated_search_metadata():
    medicine = SimpleNamespace(
        id=uuid.UUID("fbe92059-2780-4be7-b4a8-b61673c8cd2a"),
        brand_name="Ace",
        generic_name="Paracetamol 500mg",
        manufacturer="Square Pharmaceuticals PLC",
        strength="500mg",
        dosage_form="Tablet",
        barcode=None,
        mrp=1.2,
        indications="Pain and fever relief",
        requires_prescription=False,
        is_active=True,
    )
    db = AsyncMock()
    db.execute.side_effect = [
        _ScalarResult(value=25),
        _ScalarResult(values=[medicine]),
    ]

    response = await get_medicines(
        q="paracetamol",
        limit=10,
        offset=20,
        db=db,
    )

    assert response.total == 25
    assert response.limit == 10
    assert response.offset == 20
    assert response.medicines[0].brand_name == "Ace"
    assert db.execute.await_count == 2


@pytest.mark.anyio
async def test_triage_response_has_label_without_confidence(monkeypatch):
    from app.api.v1 import ml

    monkeypatch.setattr(
        ml,
        "assess_symptoms",
        lambda _: {
            "triage_category": "routine",
            "status_label": "ROUTINE",
            "recommended_specialty": "General Medicine",
            "red_flags": [],
            "action": "Book a routine doctor appointment.",
            "confidence": 0.9,
            "safety_override": False,
            "disclaimer": "Triage only.",
        },
    )

    response = await triage_symptoms(TriageRequest(symptom_text="headache"))
    payload = response.model_dump()

    assert "confidence" not in payload
    assert payload["data_label"] == "Sample data - not a medical diagnosis"
    assert payload["red_flags"] == []
    assert payload["disclaimer"] == "Triage only."


@pytest.mark.parametrize(
    "symptom_text",
    [
        "কাশি, পেট ব্যথা, শ্বাসকষ্ট, দুর্বলতা",
        "cough, stomach pain, shortness of breath, weakness",
    ],
)
def test_triage_endpoint_handles_bengali_and_english_symptoms(symptom_text):
    response = TestClient(app).post(
        "/api/v1/ml/triage",
        json={"symptom_text": symptom_text},
    )

    assert response.status_code == 200
    payload = response.json()
    assert payload["triage_category"] in {
        "emergency",
        "urgent",
        "routine",
        "self_care",
        "insufficient",
    }
    assert payload["data_label"] == "Sample data - not a medical diagnosis"


@pytest.mark.anyio
async def test_medicine_search_response_has_data_label():
    medicine = SimpleNamespace(
        id="eae92059-2780-4be7-b4a8-b61673c8cd2a",
        brand_name="Napa",
        generic_name="Paracetamol",
        manufacturer="Demo manufacturer",
        strength="500 mg",
        dosage_form="Tablet",
        barcode=None,
        mrp=10.0,
        requires_prescription=False,
        is_active=True,
    )
    db = AsyncMock()
    db.execute.side_effect = [
        _ScalarResult(value=1),
        _ScalarResult(values=[medicine]),
    ]

    response = await search_medicines("napa", 20, 0, db)

    assert response.data_label == "Sample data"
    assert response.total == 1


def test_seeded_medicines_cover_catalog_and_have_indications():
    from app.core.medicine_seeder import SAMPLE_MEDICINES

    assert len(SAMPLE_MEDICINES) >= 150
    assert all(
        medicine["brand_name"]
        and medicine["generic_name"]
        and medicine["dosage_form"]
        and medicine["manufacturer"]
        and medicine["mrp"] > 0
        and medicine["extra_data"]["indications"]
        for medicine in SAMPLE_MEDICINES
    )
    paracetamol_brands = {
        medicine["brand_name"]
        for medicine in SAMPLE_MEDICINES
        if medicine["generic_name"] == "Paracetamol 500mg"
        and medicine["dosage_form"] == "Tablet"
    }
    assert {"Napa", "Ace", "Renova", "Fast"} <= paracetamol_brands


def test_seeded_pharmacies_cover_requested_dhaka_areas():
    from app.core.pharmacy_seeder import SAMPLE_PHARMACIES

    assert len(SAMPLE_PHARMACIES) >= 60
    areas = {pharmacy["area"] for pharmacy in SAMPLE_PHARMACIES}
    assert {
        "Mirpur-1",
        "Mirpur-2",
        "Mirpur-10",
        "Mirpur-11",
        "Mirpur-12",
        "Dhanmondi",
        "Uttara",
        "Gulshan",
        "Banani",
        "Mohammadpur",
        "Panthapath",
        "Shahbagh",
        "Motijheel",
        "Badda",
        "Rampura",
        "Jatrabari",
    } <= areas
    assert all(
        pharmacy["phone"]
        and pharmacy["opening_hours"]
        and -90 <= pharmacy["latitude"] <= 90
        and -180 <= pharmacy["longitude"] <= 180
        for pharmacy in SAMPLE_PHARMACIES
    )


@pytest.mark.anyio
async def test_medicine_alternatives_match_exact_generic_and_form():
    source = SimpleNamespace(
        id=uuid.UUID("eae92059-2780-4be7-b4a8-b61673c8cd2a"),
        brand_name="Napa",
        generic_name="Paracetamol 500mg",
        manufacturer="Beximco Pharmaceuticals Ltd.",
        strength="500mg",
        dosage_form="Tablet",
        barcode=None,
        mrp=1.5,
        indications="Pain and fever relief",
        requires_prescription=False,
        is_active=True,
    )
    alternative = SimpleNamespace(
        id=uuid.UUID("fbe92059-2780-4be7-b4a8-b61673c8cd2a"),
        brand_name="Ace",
        generic_name="Paracetamol 500mg",
        manufacturer="Square Pharmaceuticals PLC",
        strength="500mg",
        dosage_form="Tablet",
        barcode=None,
        mrp=1.2,
        indications="Pain and fever relief",
        requires_prescription=False,
        is_active=True,
    )
    pharmacy = SimpleNamespace(
        id=uuid.UUID("ee992059-2780-4be7-b4a8-b61673c8cd2a"),
        name="Sample Pharmacy",
        address="Sample address",
        phone="01XXXXXXXX1 (sample)",
        opening_hours="09:00-21:00 (sample)",
        latitude=23.8,
        longitude=90.3,
    )
    inventory = SimpleNamespace(
        medicine_id=alternative.id,
        stock_status="in_stock",
        quantity=5,
        price_per_unit=1.2,
        price=1.2,
    )
    db = AsyncMock()
    db.execute.side_effect = [
        _ScalarResult(value=source),
        _ScalarResult(value=1),
        _ScalarResult(values=[alternative]),
        SimpleNamespace(all=lambda: [(inventory, pharmacy, 0.3)]),
    ]

    response = await get_medicine_alternatives(
        source.id,
        lat=23.8,
        lng=90.3,
        radius_km=10,
        limit=20,
        offset=0,
        db=db,
    )

    assert response.generic_name == source.generic_name
    assert [item.brand_name for item in response.alternatives] == ["Ace"]
    assert response.total == 1
    assert response.limit == 20
    assert response.offset == 0
    stock = response.alternatives[0].pharmacy_availability[0]
    assert stock.pharmacy_name == pharmacy.name
    assert stock.stock_status == "in_stock"
    assert stock.distance_km == 0.3
    assert response.data_label == "Sample data"


@pytest.mark.anyio
async def test_medicine_detail_includes_same_generic_alternatives():
    source = SimpleNamespace(
        id=uuid.UUID("eae92059-2780-4be7-b4a8-b61673c8cd2a"),
        brand_name="Napa",
        generic_name="Paracetamol 500mg",
        manufacturer="Beximco Pharmaceuticals Ltd.",
        strength="500mg",
        dosage_form="Tablet",
        barcode=None,
        mrp=1.5,
        indications="Pain and fever relief",
        requires_prescription=False,
        is_active=True,
    )
    alternative = SimpleNamespace(
        id=uuid.UUID("fbe92059-2780-4be7-b4a8-b61673c8cd2a"),
        brand_name="Ace",
        generic_name="Paracetamol 500mg",
        manufacturer="Square Pharmaceuticals PLC",
        strength="500mg",
        dosage_form="Tablet",
        barcode=None,
        mrp=1.2,
        indications="Pain and fever relief",
        requires_prescription=False,
        is_active=True,
    )
    db = AsyncMock()
    db.execute.side_effect = [
        _ScalarResult(value=source),
        _ScalarResult(value=1),
        _ScalarResult(values=[alternative]),
    ]

    response = await get_medicine(source.id, db, limit=20, offset=0)

    assert [item.brand_name for item in response.alternatives] == ["Ace"]


@pytest.mark.anyio
async def test_nearby_pharmacies_response_has_data_label(monkeypatch):
    from app.api.v1 import pharmacies as pharmacy_api

    monkeypatch.setattr(
        pharmacy_api,
        "_fetch_osm_pharmacies",
        AsyncMock(return_value=[]),
    )
    pharmacy = {
        "id": "eae92059-2780-4be7-b4a8-b61673c8cd2a",
        "name": "Demo Pharmacy",
        "address": "Demo address",
        "area": "Demo area",
        "city": "Dhaka",
        "phone": None,
        "is_active": True,
        "is_verified": False,
        "latitude": 23.8103,
        "longitude": 90.4125,
        "distance_km": 1.2,
    }
    db = AsyncMock()
    db.execute.return_value = _MappingResult([pharmacy])

    response = await find_nearby_pharmacies(23.8103, 90.4125, 5.0, db)

    assert response.data_label == (
        "Sample pharmacy entries; registered partner data may vary"
    )
    assert response.pharmacies[0].latitude == 23.8103


@pytest.mark.anyio
async def test_demo_doctors_have_sample_label():
    db = AsyncMock()
    db.execute.return_value = _ScalarResult(values=[
        SimpleNamespace(
            id="demo-doc-1",
            name="নমুনা ডাক্তার",
            specialty="সাধারণ",
            hospital="নমুনা হাসপাতাল",
            experience_years=10,
            rating=48,
            fee=800,
            distance_km=12,
            available=True,
        )
    ])
    response = await doctors(db)

    assert response["data_label"] == "নমুনা ডেটা · Sample data"
    assert response["doctors"]


@pytest.mark.anyio
async def test_demo_appointment_creation_has_sample_label():
    doctor = SimpleNamespace(
        id=uuid.UUID("11111111-1111-1111-1111-111111111111"),
        name="নমুনা ডাক্তার",
        specialty="সাধারণ",
        fee=800,
    )
    db = AsyncMock()
    db.get.return_value = doctor
    slot = SimpleNamespace(is_booked=False)
    db.execute.side_effect = [
        None,
        SimpleNamespace(scalar_one_or_none=lambda: slot),
    ]
    user = SimpleNamespace(id="22222222-2222-2222-2222-222222222222")

    response = await create_appointment(
        AppointmentCreate(
            doctor_id=str(doctor.id),
            date="2026-11-23",
            time="10:30 AM",
            consultation_type="ভিডিও",
        ),
        user,
        db,
    )

    assert response["status"] == "upcoming"
    assert response["data_label"] == "নমুনা ডেটা · Sample data"


@pytest.mark.anyio
async def test_user_a_reads_only_user_a_records_orders_appointments_and_sos():
    from app.api.v1.demo import list_appointments, list_sos

    user_a_id = uuid.UUID("aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa")
    user_a = SimpleNamespace(id=user_a_id)
    for reader in (
        lambda db: list_records(None, user_a, db),
        lambda db: list_orders(user_a, db),
        lambda db: list_appointments(user_a, db),
        lambda db: list_sos(user_a, db),
    ):
        db = AsyncMock()
        db.execute.return_value = _ScalarResult(values=[])

        await reader(db)

        statement = db.execute.await_args.args[0]
        assert user_a_id in statement.compile().params.values()


@pytest.mark.anyio
async def test_patient_role_cannot_update_pharmacy_inventory():
    from fastapi import HTTPException

    pharmacy_id = uuid.uuid4()
    request = InventoryUpdateRequest(
        medicine_id=uuid.uuid4(),
        stock_status=StockStatus.IN_STOCK,
    )
    patient = SimpleNamespace(role=SimpleNamespace(name="patient"))

    with pytest.raises(HTTPException) as error:
        await update_pharmacy_inventory(
            pharmacy_id,
            request,
            AsyncMock(),
            patient,
        )

    assert error.value.status_code == 403


@pytest.mark.anyio
async def test_demo_order_creation_requires_no_real_payment():
    db = AsyncMock()
    db.add = Mock()
    user = SimpleNamespace(id="bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb")

    from app.api.v1.demo import OrderCreate

    response = await create_order(
        OrderCreate(items=[{"name": "নমুনা ওষুধ", "quantity": 1}], total=10),
        user,
        db,
    )

    assert response["status"] == "placed"
    assert response["payment_status"] == "unpaid"
    assert response["notice"] == "Payment is pending; no charge has been made."


@pytest.mark.anyio
async def test_demo_payment_is_labeled_and_scoped_to_appointment_owner():
    appointment_id = "11111111-1111-1111-1111-111111111111"
    user_id = "22222222-2222-2222-2222-222222222222"
    appointment = SimpleNamespace(id=appointment_id, user_id=user_id)
    db = AsyncMock()
    db.get.return_value = appointment

    response = await create_demo_payment(
        DemoPaymentCreate(appointment_id=appointment_id),
        SimpleNamespace(id=user_id),
        db,
    )

    assert response["payment_id"] == f"demo-{appointment_id}"
    assert response["status"] == "demo_complete"
    assert response["notice"] == "Demo payment. No real money is charged."
    assert response["data_label"] == "নমুনা ডেটা · Sample data"
    db.commit.assert_not_awaited()


@pytest.mark.anyio
async def test_demo_payment_cannot_use_another_users_appointment():
    from fastapi import HTTPException

    appointment_id = "11111111-1111-1111-1111-111111111111"
    appointment = SimpleNamespace(
        id=appointment_id,
        user_id="33333333-3333-3333-3333-333333333333",
    )
    db = AsyncMock()
    db.get.return_value = appointment

    with pytest.raises(HTTPException) as error:
        await create_demo_payment(
            DemoPaymentCreate(appointment_id=appointment_id),
            SimpleNamespace(id="22222222-2222-2222-2222-222222222222"),
            db,
        )

    assert error.value.status_code == 404
    db.commit.assert_not_awaited()


@pytest.mark.anyio
async def test_demo_order_history_includes_created_date():
    created_at = datetime(2026, 11, 25, 1, 0, tzinfo=timezone.utc)
    order = SimpleNamespace(
        id="order-1",
        items='[{"name":"Sample medicine","quantity":1}]',
        total=12,
        status="placed",
        payment_status="unpaid",
        demo_payment_notice="Demo payment. No real money is charged.",
        created_at=created_at,
    )
    db = AsyncMock()
    db.execute.return_value = _ScalarResult(values=[order])

    response = await list_orders(SimpleNamespace(id="user-1"), db)

    assert response["orders"][0]["created_at"] == created_at.isoformat()


@pytest.mark.anyio
async def test_doctor_seeder_adds_sample_entries_when_empty():
    from unittest.mock import MagicMock
    from app.core.design_seeder import seed_design_batch2

    empty_result = SimpleNamespace(
        scalars=lambda: SimpleNamespace(first=lambda: None),
    )
    db = MagicMock()
    db.execute = AsyncMock(side_effect=[empty_result, empty_result])
    db.commit = AsyncMock()

    await seed_design_batch2(db)

    seeded_doctors = db.add_all.call_args_list[0].args[0]
    assert len(seeded_doctors) == 3
    assert all(doctor.name and doctor.specialty and doctor.fee > 0 for doctor in seeded_doctors)


@pytest.mark.anyio
async def test_blood_request_hides_contact_from_non_participants():
    from app.api.v1.demo import list_blood

    requester_id = uuid.uuid4()
    donor_id = uuid.uuid4()
    request = SimpleNamespace(
        id=uuid.uuid4(),
        user_id=requester_id,
        blood_group="A+",
        location="Sample location",
        urgency="Urgent",
        hospital="Sample hospital",
        units_needed=2,
        status="accepted",
        requester_name="Sample requester",
        requester_phone="requester sample phone",
        donor_user_id=donor_id,
        donor_name="Sample donor",
        donor_phone="donor sample phone",
    )
    db = AsyncMock()
    db.execute.return_value = _ScalarResult(values=[request])

    response = await list_blood(SimpleNamespace(id=uuid.uuid4()), db)

    assert "requester_phone" not in response["requests"][0]
    assert "donor_phone" not in response["requests"][0]
    assert response["data_label"] == "নমুনা ডেটা · Sample data"


@pytest.mark.anyio
async def test_blood_requester_sees_accepted_donor_contact():
    from app.api.v1.demo import list_blood

    requester_id = uuid.uuid4()
    request = SimpleNamespace(
        id=uuid.uuid4(),
        user_id=requester_id,
        blood_group="A+",
        location="Sample location",
        urgency="Urgent",
        hospital="Sample hospital",
        units_needed=1,
        status="accepted",
        requester_name="Sample requester",
        requester_phone="requester sample phone",
        donor_user_id=uuid.uuid4(),
        donor_name="Sample donor",
        donor_phone="donor sample phone",
    )
    db = AsyncMock()
    db.execute.return_value = _ScalarResult(values=[request])

    response = await list_blood(SimpleNamespace(id=requester_id), db)

    assert response["requests"][0]["requester_phone"] == "requester sample phone"
    assert response["requests"][0]["donor_name"] == "Sample donor"
    assert response["requests"][0]["donor_phone"] == "donor sample phone"


@pytest.mark.anyio
async def test_blood_donor_accept_sets_donor_and_accepted_status():
    from app.api.v1.demo import BloodAccept, accept_blood_request

    request_id = uuid.uuid4()
    request = SimpleNamespace(
        id=request_id,
        user_id=uuid.uuid4(),
        blood_group="B+",
        location="Sample location",
        urgency="Normal",
        hospital="Sample hospital",
        units_needed=1,
        status="open",
        requester_name="Sample requester",
        requester_phone="requester sample phone",
        donor_user_id=None,
        donor_name=None,
        donor_phone=None,
    )
    donor_id = uuid.uuid4()
    donor = SimpleNamespace(
        id=donor_id,
        full_name="Sample data donor",
        phone_number="donor sample phone",
    )
    db = AsyncMock()
    db.get.return_value = request

    response = await accept_blood_request(
        str(request_id),
        BloodAccept(),
        donor,
        db,
    )

    assert request.status == "accepted"
    assert request.donor_user_id == donor_id
    assert response["is_donor"] is True
    assert response["requester_phone"] == "requester sample phone"
    db.commit.assert_awaited_once()
