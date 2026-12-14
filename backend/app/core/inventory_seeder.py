"""
Seeds clearly labeled sample pharmacy inventory for demonstration.
"""

import logging
import re

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.medicine import MedicineCatalog, PharmacyInventory
from app.models.pharmacy import Pharmacy

logger = logging.getLogger(__name__)

_INVENTORY_PRODUCTS = {
    "Napa": ("Paracetamol 500 mg", "Tablet"),
    "Ace": ("Paracetamol 500 mg", "Tablet"),
    "Renova": ("Paracetamol 500 mg", "Tablet"),
    "Fast": ("Paracetamol 500 mg", "Tablet"),
    "Napa Extra": ("Paracetamol + Caffeine 500 mg + 65 mg", "Tablet"),
    "Ace Plus": ("Paracetamol + Caffeine 500 mg + 65 mg", "Tablet"),
    "Seclo": ("Omeprazole 20 mg", "Capsule"),
    "Losectil": ("Omeprazole 20 mg", "Capsule"),
    "Omenix": ("Omeprazole 20 mg", "Capsule"),
    "Sergel": ("Esomeprazole 20 mg", "Capsule"),
    "Maxpro": ("Esomeprazole 20 mg", "Tablet"),
    "Exium": ("Esomeprazole 20 mg", "Capsule"),
    "Zimax": ("Azithromycin 500 mg", "Tablet"),
    "Cef-3": ("Cefixime 200 mg", "Capsule"),
    "Comet": ("Metformin 500 mg", "Tablet"),
    "Bigmet": ("Metformin 500 mg", "Tablet"),
    "Amdocal": ("Amlodipine 5 mg", "Tablet"),
    "Amlopin": ("Amlodipine 5 mg", "Tablet"),
    "Monas": ("Montelukast Sodium 10 mg", "Tablet"),
    "Montair": ("Montelukast 10 mg", "Tablet"),
    "Alatrol": ("Cetirizine 10 mg", "Tablet"),
    "Acitrin": ("Cetirizine 10 mg", "Tablet"),
    "Orsaline-N": ("Oral Rehydration Salts 27.9 g", "Powder"),
    "Orsaline": ("Oral Rehydration Salts 27.9 g", "Powder"),
}

_STOCK_STATUSES = ("in_stock", "in_stock", "low_stock", "out_of_stock")


def _normalise_product(value: str | None) -> str:
    return re.sub(r"\s+", "", (value or "").casefold())


def _select_inventory_medicines(
    medicines: list[MedicineCatalog],
) -> list[MedicineCatalog]:
    by_brand: dict[str, list[MedicineCatalog]] = {}
    for medicine in medicines:
        by_brand.setdefault(medicine.brand_name, []).append(medicine)

    selected = []
    for brand_name, (generic_name, dosage_form) in _INVENTORY_PRODUCTS.items():
        candidates = by_brand.get(brand_name, [])
        target_generic = _normalise_product(generic_name)
        target_form = _normalise_product(dosage_form)
        matching = [
            medicine
            for medicine in candidates
            if target_generic
            in {
                _normalise_product(medicine.generic_name),
                _normalise_product(
                    f"{medicine.generic_name} {medicine.strength or ''}"
                ),
            }
            and _normalise_product(medicine.dosage_form).startswith(target_form)
        ]
        if matching:
            selected.append(matching[0])
        elif candidates:
            selected.append(candidates[0])
        else:
            logger.warning(
                "Sample inventory seed skipped: medicine=%s",
                brand_name,
            )
    return selected


async def seed_inventory(db: AsyncSession) -> None:
    pharmacy_result = await db.execute(
        select(Pharmacy)
        .where(Pharmacy.name.like("Sample Pharmacy - %"))
        .order_by(Pharmacy.city.asc(), Pharmacy.area.asc(), Pharmacy.name.asc())
    )
    pharmacies = pharmacy_result.scalars().all()
    medicine_result = await db.execute(
        select(MedicineCatalog).where(
            MedicineCatalog.brand_name.in_(_INVENTORY_PRODUCTS),
            MedicineCatalog.is_active.is_(True),
        ).order_by(
            MedicineCatalog.brand_name.asc(),
            MedicineCatalog.mrp.asc().nulls_last(),
            MedicineCatalog.source_brand_id.asc().nulls_last(),
        )
    )
    medicines = medicine_result.scalars().all()
    selected_medicines = _select_inventory_medicines(medicines)
    existing_rows = []
    if pharmacies and medicines:
        existing_result = await db.execute(
            select(PharmacyInventory).where(
                PharmacyInventory.pharmacy_id.in_(
                    [pharmacy.id for pharmacy in pharmacies]
                ),
                PharmacyInventory.medicine_id.in_(
                    [medicine.id for medicine in medicines]
                ),
            )
        )
        existing_rows = existing_result.scalars().all()
    existing_by_pair = {
        (inventory.pharmacy_id, inventory.medicine_id): inventory
        for inventory in existing_rows
    }

    inserted = 0
    refreshed = 0
    skipped = 0
    for pharmacy_index, pharmacy in enumerate(pharmacies):
        for medicine_index, medicine in enumerate(selected_medicines):

            stock_status = _STOCK_STATUSES[
                (pharmacy_index + medicine_index) % len(_STOCK_STATUSES)
            ]
            quantity = {
                "in_stock": 24 + (pharmacy_index * 7 + medicine_index * 3) % 120,
                "low_stock": 1 + (pharmacy_index + medicine_index) % 8,
                "out_of_stock": 0,
            }[stock_status]
            price = float(medicine.mrp) if medicine.mrp is not None else None
            existing = existing_by_pair.get((pharmacy.id, medicine.id))

            if existing is None:
                db.add(
                    PharmacyInventory(
                        pharmacy_id=pharmacy.id,
                        medicine_id=medicine.id,
                        stock_status=stock_status,
                        quantity=quantity,
                        price=price,
                        price_per_unit=price,
                        notes=(
                            "Sample data - illustrative stock and price; "
                            "confirm availability with the pharmacy."
                        ),
                        is_available=stock_status != "out_of_stock",
                    )
                )
                inserted += 1
                continue

            if existing.notes and existing.notes.startswith("Sample data"):
                existing.stock_status = stock_status
                existing.quantity = quantity
                existing.price = price
                existing.price_per_unit = price
                existing.is_available = stock_status != "out_of_stock"
                existing.notes = (
                    "Sample data - illustrative stock and price; "
                    "confirm availability with the pharmacy."
                )
                refreshed += 1
            else:
                skipped += 1

    await db.commit()
    logger.info(
        "Sample data inventory seeding complete: "
        "inserted=%s refreshed=%s skipped=%s pharmacies=%s medicines=%s",
        inserted,
        refreshed,
        skipped,
        len(pharmacies),
        len(selected_medicines),
    )
