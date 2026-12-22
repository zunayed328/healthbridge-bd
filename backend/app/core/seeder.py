import asyncio
import uuid

from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select
from app.core.database import AsyncSessionLocal
from app.models.user import Role

DEFAULT_ROLES = [
    {
        "name": "patient",
        "description": "Regular patient user",
    },
    {
        "name": "doctor",
        "description": "Doctor account",
    },
    {
        "name": "pharmacy",
        "description": "Pharmacy staff or owner",
    },
    {
        "name": "admin",
        "description": "Platform administrator",
    },
]


async def seed_roles(db: AsyncSession) -> None:
    for role_data in DEFAULT_ROLES:
        result = await db.execute(
            select(Role).where(Role.name == role_data["name"])
        )
        existing = result.scalar_one_or_none()
        if not existing:
            role = Role(
                id=uuid.uuid4(),
                name=role_data["name"],
                description=role_data["description"],
            )
            db.add(role)
            print(f"Created role: {role_data['name']}")
        else:
            print(f"Role already exists: {role_data['name']}")
    await db.commit()
    print("Roles seeding complete!")


async def seed_initial_data(db: AsyncSession) -> None:
    from app.core.design_seeder import seed_design_batch2
    from app.core.inventory_seeder import seed_inventory
    from app.core.bulk_medicine_importer import DATA_DIR, import_medicines
    from app.core.medicine_seeder import seed_medicines
    from app.core.pharmacy_seeder import seed_pharmacies
    from app.services.doctor_directory import sync_all_approved_doctors

    await seed_roles(db)
    if (DATA_DIR / "medicine.csv").is_file():
        await import_medicines(db, DATA_DIR)
    else:
        await seed_medicines(db)
    await seed_pharmacies(db)
    await seed_inventory(db)
    await seed_design_batch2(db)
    await sync_all_approved_doctors(db)


async def run_seeder():
    async with AsyncSessionLocal() as db:
        await seed_initial_data(db)


if __name__ == "__main__":
    asyncio.run(run_seeder())
