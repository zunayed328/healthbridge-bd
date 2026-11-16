import sys
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import AsyncMock

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.api.v1.webhooks import mock_whatsapp_webhook
from app.schemas.whatsapp import MockWhatsAppRequest


@pytest.fixture
def anyio_backend():
    return "asyncio"


class _ScalarResult:
    def __init__(self, value):
        self.value = value

    def first(self):
        return self.value


class _ExecuteResult:
    def __init__(self, value=None, rows=None):
        self.value = value
        self.rows = rows or []

    def scalars(self):
        return _ScalarResult(self.value)

    def all(self):
        return self.rows


@pytest.mark.anyio
async def test_known_medicine_returns_availability():
    medicine = SimpleNamespace(id="medicine-1", brand_name="Napa")
    pharmacy = SimpleNamespace(name="Demo Pharmacy")
    inventory = SimpleNamespace(stock_status="in_stock")
    db = AsyncMock()
    db.execute.side_effect = [
        _ExecuteResult(value=medicine),
        _ExecuteResult(rows=[(pharmacy, inventory)]),
    ]

    response = await mock_whatsapp_webhook(
        MockWhatsAppRequest(from_="ignored", text="napa in"),
        db,
    )

    assert "Demo Pharmacy: in stock" in response
    assert response.endswith("[Mock demo - sample data]")


@pytest.mark.anyio
async def test_unknown_medicine_returns_not_found():
    db = AsyncMock()
    db.execute.return_value = _ExecuteResult(value=None)

    response = await mock_whatsapp_webhook(
        MockWhatsAppRequest(from_="ignored", text="unknown medicine"),
        db,
    )

    assert "Medicine not found" in response
    assert response.endswith("[Mock demo - sample data]")


@pytest.mark.anyio
async def test_text_over_200_characters_is_rejected():
    with pytest.raises(ValueError):
        MockWhatsAppRequest(from_="ignored", text="x" * 201)


@pytest.mark.anyio
async def test_empty_text_returns_bilingual_help():
    db = AsyncMock()

    response = await mock_whatsapp_webhook(
        MockWhatsAppRequest(from_="ignored", text="  "),
        db,
    )

    assert "ওষুধের নাম লিখুন" in response
    assert "Send a medicine name" in response
    assert response.endswith("[Mock demo - sample data]")
    db.execute.assert_not_called()
