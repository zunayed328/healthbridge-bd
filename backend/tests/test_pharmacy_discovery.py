import sys
import uuid
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import AsyncMock, Mock

import httpx
import pytest
from fastapi import HTTPException

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.api.v1 import pharmacies as pharmacy_api
from app.core.inventory_seeder import seed_inventory
from app.core.pharmacy_seeder import SAMPLE_PHARMACIES
from app.schemas.pharmacy import MyPharmacyCreate, PharmacyResponse


@pytest.fixture
def anyio_backend():
    return "asyncio"


class _MappingResult:
    def __init__(self, rows):
        self.rows = rows

    def mappings(self):
        return self

    def all(self):
        return self.rows


class _ScalarResult:
    def __init__(self, value=None):
        self.value = value

    def scalar_one_or_none(self):
        return self.value


class _CollectionResult:
    def __init__(self, values):
        self.values = values

    def scalars(self):
        return self

    def all(self):
        return self.values


def _local_row(index=1, owner_id=None):
    return {
        "id": str(uuid.UUID(int=index)),
        "name": f"Sample Pharmacy {index}",
        "address": "Sample location",
        "area": "Sample area",
        "city": "Dhaka",
        "phone": None,
        "is_active": True,
        "is_verified": owner_id is not None,
        "owner_id": owner_id,
        "latitude": 23.8 + index / 10000,
        "longitude": 90.3,
        "distance_km": index / 10,
    }


def _pharmacy_owner():
    return SimpleNamespace(
        id=uuid.uuid4(),
        is_active=True,
        role=SimpleNamespace(name="pharmacy"),
    )


def _registration_payload():
    return MyPharmacyCreate(
        name="Community Pharmacy",
        address="Test address",
        area="Test area",
        city="Sylhet",
        dgda_license_number="SELF-REPORTED-123",
        phone="01700000000",
        opening_hours="09:00-21:00",
        latitude=24.8949,
        longitude=91.8687,
    )


def test_seeded_pharmacies_cover_dhaka_and_regional_hubs_as_sample_data():
    assert len(SAMPLE_PHARMACIES) >= 60
    assert {
        "Dhaka",
        "Chattogram",
        "Sylhet",
        "Rajshahi",
        "Khulna",
        "Gazipur",
        "Narayanganj",
    }.issubset({pharmacy["city"] for pharmacy in SAMPLE_PHARMACIES})
    assert all(
        pharmacy["name"].startswith("Sample Pharmacy - ")
        and "(sample)" in pharmacy["phone"]
        and "(sample)" in pharmacy["opening_hours"]
        for pharmacy in SAMPLE_PHARMACIES
    )


@pytest.mark.anyio
async def test_nearby_falls_back_to_unverified_osm_when_partner_count_is_low(
    monkeypatch,
):
    osm_pharmacy = PharmacyResponse(
        id="osm:node:9123",
        name="OSM Community Pharmacy",
        address="OSM address",
        area="Zindabazar",
        city="Sylhet",
        phone=None,
        is_active=True,
        is_verified=False,
        latitude=24.8950,
        longitude=91.8688,
        source="unverified_osm",
        status_badge="Community Map · স্টক তথ্য নেই",
    )
    fetch_osm = AsyncMock(return_value=[osm_pharmacy])
    monkeypatch.setattr(pharmacy_api, "_fetch_osm_pharmacies", fetch_osm)
    db = AsyncMock()
    db.execute.return_value = _MappingResult([_local_row()])

    response = await pharmacy_api.find_nearby_pharmacies(
        24.8949,
        91.8687,
        10,
        db,
    )

    fetch_osm.assert_awaited_once_with(24.8949, 91.8687, 10000)
    assert response.total == 2
    assert {item.source for item in response.pharmacies} == {
        "sample",
        "unverified_osm",
    }
    osm_result = next(
        item for item in response.pharmacies if item.source == "unverified_osm"
    )
    assert osm_result.status_badge == (
        "Community Map · স্টক তথ্য নেই"
    )
    assert osm_result.distance_km is not None


@pytest.mark.anyio
async def test_nearby_skips_osm_when_five_partner_pharmacies_are_found(
    monkeypatch,
):
    fetch_osm = AsyncMock(return_value=[])
    monkeypatch.setattr(pharmacy_api, "_fetch_osm_pharmacies", fetch_osm)
    owner_id = uuid.uuid4()
    db = AsyncMock()
    db.execute.return_value = _MappingResult(
        [_local_row(index, owner_id) for index in range(1, 6)]
    )

    response = await pharmacy_api.find_nearby_pharmacies(
        23.8,
        90.3,
        5,
        db,
    )

    fetch_osm.assert_not_awaited()
    assert response.total == 5
    assert all(item.source == "partner" for item in response.pharmacies)


@pytest.mark.anyio
async def test_nearby_uses_the_radius_result_when_ids_are_uuid_objects(
    monkeypatch,
):
    monkeypatch.setattr(
        pharmacy_api, "_fetch_osm_pharmacies", AsyncMock(return_value=[])
    )
    fallback = AsyncMock(return_value=[])
    monkeypatch.setattr(pharmacy_api, "_database_fallback_pharmacies", fallback)
    row = {**_local_row(), "id": uuid.UUID(int=1)}
    db = AsyncMock()
    db.execute.return_value = _MappingResult([row])

    response = await pharmacy_api.find_nearby_pharmacies(23.8, 90.3, 5, db)

    fallback.assert_not_awaited()
    assert [item.id for item in response.pharmacies] == [str(uuid.UUID(int=1))]


def test_osm_element_reads_way_center_and_marks_listing_unverified():
    pharmacy = pharmacy_api._osm_pharmacy(
        {
            "type": "way",
            "id": 77,
            "center": {"lat": 24.8949, "lon": 91.8687},
            "tags": {
                "amenity": "pharmacy",
                "name": "Community Pharmacy",
                "addr:suburb": "Zindabazar",
                "contact:phone": "+8801700000000",
            },
        }
    )

    assert pharmacy is not None
    assert pharmacy.id == "osm:way:77"
    assert pharmacy.latitude == 24.8949
    assert pharmacy.phone == "+8801700000000"
    assert pharmacy.source == "unverified_osm"
    assert pharmacy.is_verified is False


@pytest.mark.anyio
async def test_inventory_seeder_links_sample_stock_for_every_city():
    pharmacies = [
        SimpleNamespace(id=uuid.uuid4(), name=f"Sample Pharmacy - {city}")
        for city in ("Dhaka", "Sylhet", "Chattogram")
    ]
    medicines = [
        SimpleNamespace(
            id=uuid.uuid4(),
            brand_name="Napa",
            generic_name="Paracetamol 500mg",
            strength="500mg",
            dosage_form="Tablet",
            mrp=1.5,
        )
    ]
    db = AsyncMock()
    db.add = Mock()
    db.execute.side_effect = [
        _CollectionResult(pharmacies),
        _CollectionResult(medicines),
        _CollectionResult([]),
    ]

    await seed_inventory(db)

    inventory = [call.args[0] for call in db.add.call_args_list]
    assert len(inventory) == len(pharmacies)
    assert {item.pharmacy_id for item in inventory} == {
        pharmacy.id for pharmacy in pharmacies
    }
    assert all(item.notes.startswith("Sample data") for item in inventory)
    db.commit.assert_awaited_once()


@pytest.mark.anyio
async def test_overpass_timeout_gracefully_returns_no_community_results(monkeypatch):
    class _TimeoutClient:
        async def __aenter__(self):
            raise httpx.TimeoutException("test timeout")

        async def __aexit__(self, *_):
            return None

    monkeypatch.setattr(
        pharmacy_api.httpx,
        "AsyncClient",
        lambda **_: _TimeoutClient(),
    )

    assert await pharmacy_api._fetch_osm_pharmacies(23.8, 90.3, 5000) == []


@pytest.mark.anyio
async def test_pharmacy_owner_can_register_unverified_gps_profile():
    user = _pharmacy_owner()
    db = AsyncMock()
    db.add = Mock()
    db.execute.return_value = _ScalarResult()

    response = await pharmacy_api.register_my_pharmacy(
        _registration_payload(),
        current_user=user,
        db=db,
    )

    created = db.add.call_args.args[0]
    assert created.owner_id == user.id
    assert created.dgda_license_number == "SELF-REPORTED-123"
    assert created.is_verified is False
    assert response.latitude == 24.8949
    assert response.is_verified is False
    db.commit.assert_awaited_once()


@pytest.mark.anyio
async def test_profile_update_resets_verification_for_review():
    user = _pharmacy_owner()
    existing = SimpleNamespace(
        id=uuid.uuid4(),
        owner_id=user.id,
        name="Existing Pharmacy",
        address="Old address",
        area="Old area",
        city="Sylhet",
        dgda_license_number="OLD-LICENSE",
        phone="01700000000",
        opening_hours="09:00-21:00",
        latitude=24.8949,
        longitude=91.8687,
        is_verified=True,
    )
    db = AsyncMock()
    db.execute.return_value = _ScalarResult(existing)

    response = await pharmacy_api.update_my_pharmacy(
        _registration_payload(),
        current_user=user,
        db=db,
    )

    assert existing.dgda_license_number == "SELF-REPORTED-123"
    assert existing.is_verified is False
    assert response.is_verified is False
    db.commit.assert_awaited_once()


@pytest.mark.anyio
async def test_non_pharmacy_user_cannot_register_a_pharmacy():
    user = _pharmacy_owner()
    user.role = SimpleNamespace(name="patient")
    db = AsyncMock()

    with pytest.raises(HTTPException) as error:
        await pharmacy_api.register_my_pharmacy(
            _registration_payload(),
            current_user=user,
            db=db,
        )

    assert getattr(error.value, "status_code", None) == 403
    db.execute.assert_not_awaited()


@pytest.mark.anyio
async def test_nearby_always_returns_road_address_and_coordinates_on_unexpected_error(
    monkeypatch,
):
    monkeypatch.setattr(
        pharmacy_api,
        "_fetch_osm_pharmacies",
        AsyncMock(return_value=[]),
    )
    db = AsyncMock()
    db.execute.side_effect = RuntimeError("db unavailable")
    db.scalar.side_effect = RuntimeError("db unavailable")

    response = await pharmacy_api.find_nearby_pharmacies(23.8041, 90.4152, 5, db)

    assert response.total == 4
    for item in response.pharmacies:
        assert item.road_address
        assert item.area
        assert item.distance_km is not None
        assert item.latitude is not None
        assert item.longitude is not None
