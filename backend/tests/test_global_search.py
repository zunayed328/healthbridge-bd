import sys
import uuid
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import AsyncMock

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.api.v1.search import global_search


class _Scalars:
    def __init__(self, values):
        self.values = values

    def all(self):
        return self.values


class _Result:
    def __init__(self, values):
        self.values = values

    def scalars(self):
        return _Scalars(self.values)


@pytest.fixture
def anyio_backend():
    return "asyncio"


@pytest.mark.anyio
async def test_global_search_returns_three_categories_and_counts_in_one_response():
    doctor = SimpleNamespace(
        id=uuid.uuid4(),
        name="Sample doctor",
        specialty="General",
        hospital="Sample clinic",
        experience_years=5,
        rating=48,
        fee=500,
        available=True,
        latitude=23.74,
        longitude=90.38,
    )
    medicine = SimpleNamespace(
        id=uuid.uuid4(),
        brand_name="Sample medicine",
        generic_name="Sample generic",
        manufacturer="Sample maker",
        strength="10 mg",
        dosage_form="Tablet",
        mrp=15,
        requires_prescription=False,
    )
    pharmacy = SimpleNamespace(
        id=uuid.uuid4(),
        name="Sample pharmacy",
        area="Sample area",
        address="Sample address",
        latitude=23.75,
        longitude=90.39,
    )
    db = AsyncMock()
    db.scalar.side_effect = [2, 1, 3]
    db.execute.side_effect = [
        _Result([doctor]),
        _Result([medicine]),
        _Result([pharmacy]),
        None,
    ]

    result = await global_search(
        q="sample",
        lat=23.7461,
        lng=90.3742,
        current_user=SimpleNamespace(id=uuid.uuid4()),
        db=db,
        limit=20,
    )

    assert result.counts.model_dump() == {
        "doctors": 2,
        "medicines": 1,
        "pharmacies": 3,
    }
    assert len(result.doctors) == 1
    assert len(result.medicines) == 1
    assert len(result.pharmacies) == 1
    assert result.doctors[0].distance_km is not None
    assert result.data_label == "Sample data"
    assert db.execute.await_count == 4
    db.commit.assert_awaited_once()


@pytest.mark.anyio
async def test_global_search_rejects_blank_query():
    from fastapi import HTTPException

    db = AsyncMock()
    with pytest.raises(HTTPException) as error:
        await global_search(
            q="   ",
            current_user=SimpleNamespace(id=uuid.uuid4()),
            db=db,
        )

    assert error.value.status_code == 422
    db.execute.assert_not_awaited()
