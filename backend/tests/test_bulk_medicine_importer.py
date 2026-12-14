import csv
import sys
from decimal import Decimal
from pathlib import Path
from unittest.mock import AsyncMock

import pytest
from sqlalchemy.dialects import postgresql

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.core import bulk_medicine_importer as importer


@pytest.fixture
def anyio_backend():
    return "asyncio"


def _write_csv(path: Path, headers: list[str], rows: list[list[str]]) -> None:
    with path.open("w", encoding="utf-8", newline="") as output:
        writer = csv.writer(output)
        writer.writerow(headers)
        writer.writerows(rows)


@pytest.fixture
def relational_csvs(tmp_path: Path) -> Path:
    _write_csv(
        tmp_path / "medicine.csv",
        [
            "brand id",
            "brand name",
            "generic",
            "strength",
            "dosage form",
            "manufacturer",
            "package container",
            "Package Size",
        ],
        [[
            "1001",
            "Sample Brand",
            "Paracetamol",
            "500 mg",
            "Tablet",
            "Sample Manufacturer",
            "Unit Price: ৳ 1.20,(100's pack: ৳ 120.00),",
            "",
        ]],
    )
    _write_csv(
        tmp_path / "generic.csv",
        ["generic id", "generic name", "drug class", "indication"],
        [["10", "Paracetamol", "Analgesic", "Pain"]],
    )
    _write_csv(
        tmp_path / "manufacturer.csv",
        ["manufacturer id", "manufacturer name"],
        [["20", "Sample Manufacturer"]],
    )
    _write_csv(
        tmp_path / "dosage form.csv",
        ["dosage form id", "dosage form name"],
        [["30", "Tablet"]],
    )
    _write_csv(
        tmp_path / "indication.csv",
        ["indication id", "indication name"],
        [["40", "Pain"]],
    )
    _write_csv(
        tmp_path / "drug class.csv",
        ["drug class id", "drug class name"],
        [["50", "Analgesic"]],
    )
    return tmp_path


def test_importer_joins_relations_and_preserves_package_price_provenance(
    relational_csvs: Path,
):
    record = next(importer.iter_medicine_records(relational_csvs))

    assert record["source_brand_id"] == "1001"
    assert record["brand_name"] == "Sample Brand"
    assert record["generic_name"] == "Paracetamol 500 mg"
    assert record["dosage_form"] == "Tablet"
    assert record["manufacturer"] == "Sample Manufacturer"
    assert record["mrp"] == Decimal("1.20")
    assert record["extra_data"]["generic_id"] == "10"
    assert record["extra_data"]["dosage_form_id"] == "30"
    assert record["extra_data"]["manufacturer_id"] == "20"
    assert record["extra_data"]["indication_id"] == "40"
    assert record["extra_data"]["drug_class_id"] == "50"
    assert record["extra_data"]["indications"] == "Pain"
    assert record["extra_data"]["price_basis"] == "listed unit price"
    assert record["extra_data"]["prescription_status_known"] is False


@pytest.mark.anyio
async def test_importer_batches_with_source_id_upsert(
    relational_csvs: Path,
    monkeypatch,
):
    records = [
        {"source_brand_id": "1001", "brand_name": "One"},
        {"source_brand_id": "1002", "brand_name": "Two"},
    ]
    monkeypatch.setattr(
        importer,
        "iter_medicine_records",
        lambda _: iter(records),
    )
    db = AsyncMock()

    imported = await importer.import_medicines(
        db,
        data_dir=relational_csvs,
        batch_size=1,
    )

    assert imported == 2
    assert db.execute.await_count == 3
    insert_statement = db.execute.await_args_list[0].args[0]
    compiled = str(insert_statement.compile(dialect=postgresql.dialect()))
    assert "ON CONFLICT (source_brand_id) DO UPDATE" in compiled
    assert "brand_name" in compiled
    assert db.commit.await_count == 1


def test_package_price_parser_uses_first_listed_price_when_no_unit_price():
    amount, basis = importer._price_from_package(
        "60 ml bottle: ৳ 20.70,100 ml bottle: ৳ 31.88"
    )

    assert amount == Decimal("20.70")
    assert basis == "first listed package price"
