import sys
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import AsyncMock

import pytest
from fastapi.testclient import TestClient

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.main import app
from app.api.v1.medicines import search_medicines
from app.api.v1.ml import triage_symptoms
from app.api.v1.pharmacies import find_nearby_pharmacies
from app.api.v1.demo import (
    AppointmentCreate,
    create_demo_appointment,
    list_demo_doctors,
)
from app.schemas.triage import TriageRequest


def test_admin_stats_requires_login():
    response = TestClient(app).get("/api/v1/admin/stats")

    assert response.status_code == 401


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


class _MappingResult:
    def __init__(self, rows):
        self.rows = rows

    def mappings(self):
        return self

    def all(self):
        return self.rows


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


@pytest.mark.anyio
async def test_nearby_pharmacies_response_has_data_label():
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

    assert response.data_label == "Sample data"
    assert response.pharmacies[0].latitude == 23.8103


@pytest.mark.anyio
async def test_demo_doctors_have_sample_label():
    response = await list_demo_doctors()

    assert response.data_label == "নমুনা ডেটা · Sample data"
    assert response.doctors


@pytest.mark.anyio
async def test_demo_appointment_creation_has_sample_label():
    response = await create_demo_appointment(
        AppointmentCreate(
            doctor_id="demo-doc-1",
            date="2026-11-23",
            time="10:30 AM",
            consultation_type="ভিডিও",
        )
    )

    assert response.status == "upcoming"
    assert response.data_label == "নমুনা ডেটা · Sample data"
