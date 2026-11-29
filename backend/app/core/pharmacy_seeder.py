import asyncio
import uuid
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select
from geoalchemy2.shape import from_shape
from shapely.geometry import Point
from app.core.database import AsyncSessionLocal
from app.models.pharmacy import Pharmacy

SAMPLE_PHARMACIES = [
    {
        "name": "Dhaka Medical Pharmacy",
        "address": "Shahbag, Dhaka-1000",
        "area": "Shahbag",
        "city": "Dhaka",
        "phone": "01711000001",
        "latitude": 23.7280,
        "longitude": 90.3980,
        "is_active": True,
        "is_verified": False,
    },
    {
        "name": "Square Pharmacy Dhanmondi",
        "address": "Road 2, Dhanmondi, Dhaka-1205",
        "area": "Dhanmondi",
        "city": "Dhaka",
        "phone": "01711000002",
        "latitude": 23.7461,
        "longitude": 90.3742,
        "is_active": True,
        "is_verified": False,
    },
    {
        "name": "Popular Pharmacy Gulshan",
        "address": "Gulshan-1, Dhaka-1212",
        "area": "Gulshan",
        "city": "Dhaka",
        "phone": "01711000003",
        "latitude": 23.7808,
        "longitude": 90.4147,
        "is_active": True,
        "is_verified": False,
    },
    {
        "name": "Ibn Sina Pharmacy Mirpur",
        "address": "Mirpur-10, Dhaka-1216",
        "area": "Mirpur",
        "city": "Dhaka",
        "phone": "01711000004",
        "latitude": 23.8072,
        "longitude": 90.3694,
        "is_active": True,
        "is_verified": False,
    },
    {
        "name": "Lazz Pharma Uttara",
        "address": "Uttara Sector-7, Dhaka-1230",
        "area": "Uttara",
        "city": "Dhaka",
        "phone": "01711000005",
        "latitude": 23.8759,
        "longitude": 90.3795,
        "is_active": True,
        "is_verified": False,
    },
]


async def seed_pharmacies(db: AsyncSession) -> None:
    for pharmacy_data in SAMPLE_PHARMACIES:
        result = await db.execute(
            select(Pharmacy).where(
                Pharmacy.name == pharmacy_data["name"]
            )
        )
        existing = result.scalar_one_or_none()
        if not existing:
            location = from_shape(
                Point(
                    pharmacy_data["longitude"],
                    pharmacy_data["latitude"],
                ),
                srid=4326,
            )
            pharmacy = Pharmacy(
                id=uuid.uuid4(),
                **pharmacy_data,
                location=location,
            )
            db.add(pharmacy)
            print(f"Sample data: added pharmacy {pharmacy_data['name']}")
        else:
            print(f"Sample data: pharmacy exists {pharmacy_data['name']}")
    await db.commit()
    print(
        f"Pharmacy seeding complete! "
        f"{len(SAMPLE_PHARMACIES)} pharmacies processed."
    )


async def run_seeder():
    async with AsyncSessionLocal() as db:
        await seed_pharmacies(db)


if __name__ == "__main__":
    asyncio.run(run_seeder())
