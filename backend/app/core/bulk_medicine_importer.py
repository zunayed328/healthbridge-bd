"""Bulk-import the supplied Bangladesh medicine catalog CSV files."""

import asyncio
import csv
import logging
import re
from decimal import Decimal, InvalidOperation
from pathlib import Path
from typing import Iterator
import uuid

from sqlalchemy import select, update
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import AsyncSessionLocal
from app.models.medicine import MedicineCatalog

logger = logging.getLogger(__name__)

DATA_DIR = Path(__file__).resolve().parents[2] / "data"
BATCH_SIZE = 1000
REQUIRED_CSV_FILES = (
    "medicine.csv",
    "generic.csv",
    "manufacturer.csv",
    "dosage form.csv",
    "indication.csv",
    "drug class.csv",
)

_CURRENCY_PRICE = re.compile(
    r"(?:\u09f3|Tk\.?|BDT)\s*([\d,]+(?:\.\d{1,2})?)",
    re.IGNORECASE,
)
_UNIT_PRICE_PREFIX = re.compile(r"^\s*Unit\s+Price\s*:", re.IGNORECASE)


def _normalise_reference(value: str | None) -> str:
    return " ".join((value or "").casefold().split())


def _read_csv(path: Path) -> Iterator[dict[str, str]]:
    with path.open("r", encoding="utf-8-sig", newline="") as source:
        reader = csv.DictReader(source)
        if reader.fieldnames is None:
            raise ValueError(f"CSV file has no header: {path}")
        yield from reader


def _reference_map(
    path: Path,
    name_column: str,
    id_column: str,
) -> dict[str, dict[str, str]]:
    references = {}
    for row in _read_csv(path):
        if id_column not in row:
            raise ValueError(f"CSV file is missing required column: {id_column}")
        key = _normalise_reference(row.get(name_column))
        if key:
            references[key] = row
    return references


def _price_from_package(value: str | None) -> tuple[Decimal | None, str]:
    package = (value or "").strip()
    if not package:
        return None, "not provided"

    match = _CURRENCY_PRICE.search(package)
    if match is None:
        return None, "not provided"

    try:
        amount = Decimal(match.group(1).replace(",", ""))
    except InvalidOperation:
        return None, "not provided"

    if amount < 0:
        return None, "not provided"
    basis = (
        "listed unit price"
        if _UNIT_PRICE_PREFIX.match(package)
        else "first listed package price"
    )
    return amount, basis


def _indication_data(
    generic: dict[str, str],
    indications: dict[str, dict[str, str]],
) -> tuple[str | None, str | None]:
    indication_name = (generic.get("indication") or "").strip()
    if not indication_name:
        return None, None
    indication = indications.get(_normalise_reference(indication_name))
    if indication is None:
        return indication_name, None
    return indication["indication name"], indication.get("indication id")


def iter_medicine_records(data_dir: Path = DATA_DIR) -> Iterator[dict]:
    for filename in REQUIRED_CSV_FILES:
        path = data_dir / filename
        if not path.is_file():
            raise FileNotFoundError(
                f"Required medicine catalog file is missing: {path}"
            )

    generics = _reference_map(
        data_dir / "generic.csv",
        "generic name",
        "generic id",
    )
    manufacturers = _reference_map(
        data_dir / "manufacturer.csv",
        "manufacturer name",
        "manufacturer id",
    )
    dosage_forms = _reference_map(
        data_dir / "dosage form.csv",
        "dosage form name",
        "dosage form id",
    )
    indications = _reference_map(
        data_dir / "indication.csv",
        "indication name",
        "indication id",
    )
    drug_classes = _reference_map(
        data_dir / "drug class.csv",
        "drug class name",
        "drug class id",
    )

    for row in _read_csv(data_dir / "medicine.csv"):
        brand_name = (row.get("brand name") or "").strip()
        generic_reference = (row.get("generic") or "").strip()
        if not brand_name or not generic_reference:
            logger.warning(
                "Skipping medicine row with missing brand or generic: "
                "brand_id=%s",
                row.get("brand id"),
            )
            continue

        generic = generics.get(_normalise_reference(generic_reference))
        generic_name = (
            generic.get("generic name", "").strip()
            if generic is not None
            else generic_reference
        )
        strength = (row.get("strength") or "").strip() or None
        full_generic_name = (
            f"{generic_name} {strength}" if strength else generic_name
        )

        dosage_form_name = (row.get("dosage form") or "").strip()
        manufacturer_name = (row.get("manufacturer") or "").strip()
        dosage_form = dosage_forms.get(_normalise_reference(dosage_form_name))
        manufacturer = manufacturers.get(
            _normalise_reference(manufacturer_name)
        )

        indication_name = None
        indication_id = None
        drug_class_name = None
        drug_class_id = None
        if generic is not None:
            indication_name, indication_id = _indication_data(
                generic,
                indications,
            )
            drug_class_name = (generic.get("drug class") or "").strip() or None
            drug_class = drug_classes.get(
                _normalise_reference(drug_class_name)
            )
            drug_class_id = (
                drug_class.get("drug class id")
                if drug_class is not None
                else None
            )

        mrp, price_basis = _price_from_package(row.get("package container"))
        extra_data = {
            "data_label": (
                "Assorted Medicine Dataset snapshot; "
                "source and licensing not independently verified"
            ),
            "source_dataset": "Assorted Medicine Dataset of Bangladesh",
            "source_record_id": (row.get("brand id") or "").strip(),
            "generic_id": generic.get("generic id") if generic else None,
            "dosage_form_id": (
                dosage_form.get("dosage form id") if dosage_form else None
            ),
            "manufacturer_id": (
                manufacturer.get("manufacturer id") if manufacturer else None
            ),
            "indication_id": indication_id,
            "indications": indication_name,
            "drug_class_id": drug_class_id,
            "drug_class": drug_class_name,
            "package_container": (row.get("package container") or "").strip()
            or None,
            "package_size": (row.get("Package Size") or "").strip() or None,
            "price_basis": price_basis,
            "prescription_status_known": False,
            "prescription_status_note": (
                "The source CSV does not specify prescription status; "
                "the catalog conservatively flags this record as requiring "
                "professional review."
            ),
        }

        yield {
            "id": uuid.uuid4(),
            "source_brand_id": (row.get("brand id") or "").strip(),
            "brand_name": brand_name,
            "generic_name": full_generic_name,
            "manufacturer": (
                manufacturer.get("manufacturer name")
                if manufacturer is not None
                else manufacturer_name
            ),
            "strength": strength,
            "dosage_form": (
                dosage_form.get("dosage form name")
                if dosage_form is not None
                else dosage_form_name
            ),
            "barcode": None,
            "mrp": mrp,
            "description": indication_name,
            "is_active": True,
            "requires_prescription": True,
            "extra_data": extra_data,
        }


def _batches(
    records: Iterator[dict],
    batch_size: int,
) -> Iterator[list[dict]]:
    batch = []
    for record in records:
        batch.append(record)
        if len(batch) == batch_size:
            yield batch
            batch = []
    if batch:
        yield batch


async def import_medicines(
    db: AsyncSession,
    data_dir: Path = DATA_DIR,
    batch_size: int = BATCH_SIZE,
) -> int:
    if batch_size < 1:
        raise ValueError("batch_size must be greater than zero")

    imported = 0
    for batch in _batches(iter_medicine_records(data_dir), batch_size):
        statement = insert(MedicineCatalog).values(batch)
        excluded = statement.excluded
        statement = statement.on_conflict_do_update(
            index_elements=["source_brand_id"],
            set_={
                "brand_name": excluded.brand_name,
                "generic_name": excluded.generic_name,
                "manufacturer": excluded.manufacturer,
                "strength": excluded.strength,
                "dosage_form": excluded.dosage_form,
                "mrp": excluded.mrp,
                "description": excluded.description,
                "is_active": excluded.is_active,
                "requires_prescription": excluded.requires_prescription,
                "extra_data": excluded.extra_data,
            },
        )
        await db.execute(statement)
        imported += len(batch)

    await db.execute(
        update(MedicineCatalog)
        .where(
            MedicineCatalog.extra_data["data_label"].as_string()
            == "Sample data",
            MedicineCatalog.source_brand_id.is_(None),
        )
        .values(is_active=False)
    )
    await db.commit()
    logger.info(
        "Medicine dataset import complete: rows=%s batch_size=%s",
        imported,
        batch_size,
    )
    return imported


async def run_importer() -> None:
    async with AsyncSessionLocal() as db:
        await import_medicines(db)


if __name__ == "__main__":
    logging.basicConfig(level=logging.INFO)
    asyncio.run(run_importer())
