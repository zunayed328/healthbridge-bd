"""
Inventory Seeder
Seeds sample pharmacy inventory data for demonstration.
This is SAMPLE DATA clearly labeled for capstone defense.
"""

import logging

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.medicine import MedicineCatalog, PharmacyInventory
from app.models.pharmacy import Pharmacy

logger = logging.getLogger(__name__)

SAMPLE_INVENTORY = [
    ("Dhaka Medical Pharmacy", "Napa", "in_stock", 150, 1.50),
    ("Dhaka Medical Pharmacy", "Napa Extra", "in_stock", 80, 2.00),
    ("Dhaka Medical Pharmacy", "Ace", "low_stock", 12, 3.50),
    ("Dhaka Medical Pharmacy", "Histacin", "in_stock", 60, 5.00),
    ("Dhaka Medical Pharmacy", "Insulin Mixtard", "low_stock", 8, 450.00),
    ("Square Pharmacy Dhanmondi", "Napa", "in_stock", 200, 1.50),
    ("Square Pharmacy Dhanmondi", "Seclo", "in_stock", 45, 8.00),
    ("Square Pharmacy Dhanmondi", "Amoxil", "out_of_stock", 0, 12.00),
    ("Square Pharmacy Dhanmondi", "ORS", "in_stock", 100, 15.00),
    ("Square Pharmacy Dhanmondi", "Insulin Mixtard", "out_of_stock", 0, 450.00),
    ("Popular Pharmacy Gulshan", "Napa", "low_stock", 15, 1.50),
    ("Popular Pharmacy Gulshan", "Napa Extra", "out_of_stock", 0, 2.00),
    ("Popular Pharmacy Gulshan", "Histacin", "in_stock", 30, 5.00),
    ("Ibn Sina Pharmacy Mirpur", "Napa", "in_stock", 120, 1.50),
    ("Ibn Sina Pharmacy Mirpur", "Ace", "in_stock", 55, 3.50),
    ("Ibn Sina Pharmacy Mirpur", "Amoxil", "in_stock", 40, 12.00),
    ("Ibn Sina Pharmacy Mirpur", "Seclo", "low_stock", 10, 8.00),
    ("Ibn Sina Pharmacy Mirpur", "ORS", "in_stock", 80, 15.00),
    ("Lazz Pharma Uttara", "Napa", "in_stock", 180, 1.50),
    ("Lazz Pharma Uttara", "Napa Extra", "in_stock", 90, 2.00),
    ("Lazz Pharma Uttara", "Histacin", "in_stock", 50, 5.00),
    ("Lazz Pharma Uttara", "Insulin Mixtard", "in_stock", 25, 450.00),
    ("Lazz Pharma Uttara", "ORS", "in_stock", 120, 15.00),
]


async def seed_inventory(db: AsyncSession) -> None:
    inserted = 0
    skipped = 0
    for pharmacy_name, medicine_name, stock_status, quantity, price in SAMPLE_INVENTORY:
        pharmacy_result = await db.execute(
            select(Pharmacy).where(Pharmacy.name == pharmacy_name)
        )
        pharmacy = pharmacy_result.scalar_one_or_none()
        medicine_result = await db.execute(
            select(MedicineCatalog).where(
                MedicineCatalog.brand_name == medicine_name
            )
        )
        medicine = medicine_result.scalar_one_or_none()
        if pharmacy is None or medicine is None:
            logger.warning(
                "Inventory seed skipped: pharmacy=%s medicine=%s",
                pharmacy_name,
                medicine_name,
            )
            skipped += 1
            continue

        existing_result = await db.execute(
            select(PharmacyInventory).where(
                PharmacyInventory.pharmacy_id == pharmacy.id,
                PharmacyInventory.medicine_id == medicine.id,
            )
        )
        if existing_result.scalar_one_or_none() is not None:
            skipped += 1
            continue

        db.add(
            PharmacyInventory(
                pharmacy_id=pharmacy.id,
                medicine_id=medicine.id,
                stock_status=stock_status,
                quantity=quantity,
                price=price,
                price_per_unit=price,
                notes="Sample data - for demonstration only",
                is_available=stock_status != "out_of_stock",
            )
        )
        inserted += 1

    await db.commit()
    logger.info(
        "Sample data inventory seeding complete: inserted=%s skipped=%s",
        inserted,
        skipped,
    )
