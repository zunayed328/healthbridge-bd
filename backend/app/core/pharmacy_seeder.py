import asyncio
import uuid

from geoalchemy2.shape import from_shape
from shapely.geometry import Point
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import AsyncSessionLocal
from app.models.pharmacy import Pharmacy


def _sample_pharmacy(
    name: str,
    address: str,
    area: str,
    phone: str,
    latitude: float,
    longitude: float,
    opening_hours: str,
    legacy_name: str | None = None,
    city: str = "Dhaka",
) -> dict:
    return {
        "name": f"Sample Pharmacy - {name}",
        "address": f"Sample location near {address}",
        "area": area,
        "city": city,
        "phone": phone,
        "latitude": latitude,
        "longitude": longitude,
        "opening_hours": f"{opening_hours} (sample)",
        "is_active": True,
        "is_verified": False,
        "legacy_name": legacy_name,
    }


SAMPLE_PHARMACIES = [
    _sample_pharmacy(
        "Shahbag",
        "Shahbag intersection, Dhaka-1000",
        "Shahbag",
        "01XXXXXXXX1 (sample)",
        23.7382,
        90.3957,
        "08:00-23:00 daily",
        "Dhaka Medical Pharmacy",
    ),
    _sample_pharmacy(
        "Dhanmondi Road 2",
        "Road 2, Dhanmondi, Dhaka-1205",
        "Dhanmondi",
        "01XXXXXXXX2 (sample)",
        23.7461,
        90.3742,
        "09:00-22:00 daily",
        "Square Pharmacy Dhanmondi",
    ),
    _sample_pharmacy(
        "Gulshan 1",
        "Gulshan-1 circle, Dhaka-1212",
        "Gulshan",
        "01XXXXXXXX3 (sample)",
        23.7808,
        90.4147,
        "08:00-23:00 daily",
        "Popular Pharmacy Gulshan",
    ),
    _sample_pharmacy(
        "Mirpur-10 Circle",
        "Mirpur-10 circle, Dhaka-1216",
        "Mirpur-10",
        "01XXXXXXXX4 (sample)",
        23.8067,
        90.3686,
        "07:00-23:00 daily",
        "Ibn Sina Pharmacy Mirpur",
    ),
    _sample_pharmacy(
        "Uttara Sector 7",
        "Sector 7, Uttara, Dhaka-1230",
        "Uttara",
        "01XXXXXXXX5 (sample)",
        23.8759,
        90.3795,
        "09:00-22:00 daily",
        "Lazz Pharma Uttara",
    ),
    _sample_pharmacy(
        "Mirpur-1 North",
        "Mirpur-1 bus stand, Dhaka-1216",
        "Mirpur-1",
        "01XXXXXXXX6 (sample)",
        23.8051,
        90.3538,
        "08:00-23:00 daily",
    ),
    _sample_pharmacy(
        "Mirpur-1 South",
        "Sony Cinema Hall area, Mirpur-1, Dhaka-1216",
        "Mirpur-1",
        "01XXXXXXXX7 (sample)",
        23.7997,
        90.3546,
        "08:00-22:00 daily",
    ),
    _sample_pharmacy(
        "Mirpur-2 Central",
        "Mirpur-2 roundabout, Dhaka-1216",
        "Mirpur-2",
        "01XXXXXXXX8 (sample)",
        23.8073,
        90.3581,
        "08:00-23:00 daily",
    ),
    _sample_pharmacy(
        "Mirpur-2 East",
        "Mirpur-2 stadium road, Dhaka-1216",
        "Mirpur-2",
        "01XXXXXXXX9 (sample)",
        23.8086,
        90.3632,
        "09:00-22:00 daily",
    ),
    _sample_pharmacy(
        "Mirpur-10 West",
        "Mirpur-10 roundabout, Dhaka-1216",
        "Mirpur-10",
        "01XXXXXXXX0 (sample)",
        23.8061,
        90.3654,
        "07:00-23:00 daily",
    ),
    _sample_pharmacy(
        "Mirpur-10 East",
        "Begum Rokeya Avenue, Mirpur-10, Dhaka-1216",
        "Mirpur-10",
        "01XXXXXXX11 (sample)",
        23.8076,
        90.3713,
        "08:00-22:00 daily",
    ),
    _sample_pharmacy(
        "Mirpur-11 Central",
        "Mirpur-11 bus stand, Dhaka-1216",
        "Mirpur-11",
        "01XXXXXXX12 (sample)",
        23.8223,
        90.3669,
        "07:00-23:00 daily",
    ),
    _sample_pharmacy(
        "Mirpur-11 Pallabi",
        "Pallabi, Mirpur-11, Dhaka-1216",
        "Mirpur-11",
        "01XXXXXXX13 (sample)",
        23.8244,
        90.3695,
        "09:00-22:00 daily",
    ),
    _sample_pharmacy(
        "Dhanmondi Road 27",
        "Road 27, Dhanmondi, Dhaka-1209",
        "Dhanmondi",
        "01XXXXXXX14 (sample)",
        23.7516,
        90.3766,
        "08:00-23:00 daily",
    ),
    _sample_pharmacy(
        "Dhanmondi Road 32",
        "Road 32, Dhanmondi, Dhaka-1209",
        "Dhanmondi",
        "01XXXXXXX15 (sample)",
        23.7467,
        90.3779,
        "09:00-22:00 daily",
    ),
    _sample_pharmacy(
        "Uttara Sector 4",
        "Sector 4, Uttara, Dhaka-1230",
        "Uttara",
        "01XXXXXXX16 (sample)",
        23.8664,
        90.3973,
        "08:00-22:00 daily",
    ),
    _sample_pharmacy(
        "Uttara Sector 11",
        "Sector 11, Uttara, Dhaka-1230",
        "Uttara",
        "01XXXXXXX17 (sample)",
        23.8798,
        90.3678,
        "09:00-23:00 daily",
    ),
    _sample_pharmacy(
        "Mohammadpur Town Hall",
        "Town Hall market, Mohammadpur, Dhaka-1207",
        "Mohammadpur",
        "01XXXXXXX18 (sample)",
        23.7656,
        90.3587,
        "08:00-23:00 daily",
    ),
    _sample_pharmacy(
        "Mohammadpur Ring Road",
        "Ring Road, Mohammadpur, Dhaka-1207",
        "Mohammadpur",
        "01XXXXXXX19 (sample)",
        23.7618,
        90.3611,
        "09:00-22:00 daily",
    ),
    _sample_pharmacy(
        "Panthapath Green Road",
        "Green Road, Panthapath, Dhaka-1205",
        "Panthapath",
        "01XXXXXXX20 (sample)",
        23.7505,
        90.3912,
        "07:00-23:00 daily",
    ),
    _sample_pharmacy(
        "Panthapath West",
        "Panthapath signal, Dhaka-1205",
        "Panthapath",
        "01XXXXXXX21 (sample)",
        23.7511,
        90.3871,
        "08:00-22:00 daily",
    ),
    _sample_pharmacy(
        "Banani Road 11",
        "Road 11, Banani, Dhaka-1213",
        "Banani",
        "01XXXXXXX22 (sample)",
        23.7936,
        90.4062,
        "09:00-23:00 daily",
    ),
    _sample_pharmacy(
        "Banani Road 17",
        "Road 17, Banani, Dhaka-1213",
        "Banani",
        "01XXXXXXX23 (sample)",
        23.7953,
        90.4037,
        "08:00-22:00 daily",
    ),
    _sample_pharmacy(
        "Dhanmondi Road 15",
        "Road 15, Dhanmondi, Dhaka-1209",
        "Dhanmondi",
        "01XXXXXXX24 (sample)",
        23.7437,
        90.3723,
        "08:00-23:00 daily",
    ),
    _sample_pharmacy(
        "Uttara Sector 9",
        "Sector 9, Uttara, Dhaka-1230",
        "Uttara",
        "01XXXXXXX25 (sample)",
        23.8718,
        90.3828,
        "09:00-22:00 daily",
    ),
    _sample_pharmacy(
        "Mirpur-12 East",
        "Pallabi bus stand area, Mirpur-12",
        "Mirpur-12",
        "01XXXXXXX26 (sample)",
        23.8265,
        90.3578,
        "08:00-22:00 daily",
    ),
    _sample_pharmacy(
        "Mirpur-12 West",
        "Mirpur-12 main road",
        "Mirpur-12",
        "01XXXXXXX27 (sample)",
        23.8261,
        90.3526,
        "09:00-23:00 daily",
    ),
    _sample_pharmacy(
        "Mirpur-1 Shah Ali",
        "Shah Ali market area, Mirpur-1",
        "Mirpur-1",
        "01XXXXXXX28 (sample)",
        23.8032,
        90.3548,
        "08:00-22:00 daily",
    ),
    _sample_pharmacy(
        "Mirpur-2 Stadium",
        "National stadium area, Mirpur-2",
        "Mirpur-2",
        "01XXXXXXX29 (sample)",
        23.8064,
        90.3604,
        "09:00-22:00 daily",
    ),
    _sample_pharmacy(
        "Mirpur-10 Senpara",
        "Senpara Parbata, Mirpur-10",
        "Mirpur-10",
        "01XXXXXXX30 (sample)",
        23.8061,
        90.3737,
        "08:00-23:00 daily",
    ),
    _sample_pharmacy(
        "Mirpur-11 Pallabi Extension",
        "Pallabi extension, Mirpur-11",
        "Mirpur-11",
        "01XXXXXXX31 (sample)",
        23.8272,
        90.3651,
        "09:00-22:00 daily",
    ),
    _sample_pharmacy(
        "Dhanmondi Road 8",
        "Road 8, Dhanmondi",
        "Dhanmondi",
        "01XXXXXXX32 (sample)",
        23.7469,
        90.3691,
        "08:00-23:00 daily",
    ),
    _sample_pharmacy(
        "Dhanmondi Road 27 North",
        "Road 27 north end, Dhanmondi",
        "Dhanmondi",
        "01XXXXXXX33 (sample)",
        23.7540,
        90.3760,
        "09:00-22:00 daily",
    ),
    _sample_pharmacy(
        "Uttara Sector 10",
        "Sector 10, Uttara",
        "Uttara",
        "01XXXXXXX34 (sample)",
        23.8716,
        90.3695,
        "08:00-22:00 daily",
    ),
    _sample_pharmacy(
        "Uttara Sector 13",
        "Sector 13, Uttara",
        "Uttara",
        "01XXXXXXX35 (sample)",
        23.8736,
        90.3962,
        "09:00-23:00 daily",
    ),
    _sample_pharmacy(
        "Gulshan-2 Circle",
        "Gulshan-2 circle",
        "Gulshan",
        "01XXXXXXX36 (sample)",
        23.7936,
        90.4157,
        "08:00-23:00 daily",
    ),
    _sample_pharmacy(
        "Banani Road 27",
        "Road 27, Banani",
        "Banani",
        "01XXXXXXX37 (sample)",
        23.7965,
        90.4069,
        "09:00-22:00 daily",
    ),
    _sample_pharmacy(
        "Mohammadpur Basila",
        "Basila road area, Mohammadpur",
        "Mohammadpur",
        "01XXXXXXX38 (sample)",
        23.7565,
        90.3482,
        "08:00-22:00 daily",
    ),
    _sample_pharmacy(
        "Panthapath East",
        "East Panthapath",
        "Panthapath",
        "01XXXXXXX39 (sample)",
        23.7500,
        90.3954,
        "08:00-23:00 daily",
    ),
    _sample_pharmacy(
        "Shahbagh Science Lab",
        "Science Laboratory intersection",
        "Shahbagh",
        "01XXXXXXX40 (sample)",
        23.7395,
        90.3846,
        "08:00-22:00 daily",
    ),
    _sample_pharmacy(
        "Motijheel Commercial Area",
        "Motijheel commercial area",
        "Motijheel",
        "01XXXXXXX41 (sample)",
        23.7331,
        90.4172,
        "08:00-22:00 daily",
    ),
    _sample_pharmacy(
        "Badda Link Road",
        "Pragati Sarani, Badda",
        "Badda",
        "01XXXXXXX42 (sample)",
        23.7805,
        90.4261,
        "08:00-23:00 daily",
    ),
    _sample_pharmacy(
        "Rampura TV Center",
        "Rampura television center area",
        "Rampura",
        "01XXXXXXX43 (sample)",
        23.7631,
        90.4254,
        "09:00-22:00 daily",
    ),
    _sample_pharmacy(
        "Jatrabari Junction",
        "Jatrabari junction",
        "Jatrabari",
        "01XXXXXXX44 (sample)",
        23.7106,
        90.4301,
        "08:00-23:00 daily",
    ),
    _sample_pharmacy(
        "Chattogram GEC",
        "GEC circle area",
        "GEC",
        "01XXXXXXX45 (sample)",
        22.3612,
        91.8214,
        "08:00-22:00 daily",
        city="Chattogram",
    ),
    _sample_pharmacy(
        "Chattogram Agrabad",
        "Agrabad commercial area",
        "Agrabad",
        "01XXXXXXX46 (sample)",
        22.3254,
        91.8112,
        "09:00-22:00 daily",
        city="Chattogram",
    ),
    _sample_pharmacy(
        "Chattogram Muradpur",
        "Muradpur intersection area",
        "Muradpur",
        "01XXXXXXX47 (sample)",
        22.3598,
        91.8150,
        "08:00-23:00 daily",
        city="Chattogram",
    ),
    _sample_pharmacy(
        "Sylhet Zindabazar",
        "Zindabazar commercial area",
        "Zindabazar",
        "01XXXXXXX48 (sample)",
        24.8949,
        91.8687,
        "08:00-22:00 daily",
        city="Sylhet",
    ),
    _sample_pharmacy(
        "Sylhet Amberkhana",
        "Amberkhana point",
        "Amberkhana",
        "01XXXXXXX49 (sample)",
        24.9042,
        91.8708,
        "09:00-22:00 daily",
        city="Sylhet",
    ),
    _sample_pharmacy(
        "Sylhet Subidbazar",
        "Subidbazar area",
        "Subidbazar",
        "01XXXXXXX50 (sample)",
        24.9116,
        91.8716,
        "08:00-23:00 daily",
        city="Sylhet",
    ),
    _sample_pharmacy(
        "Rajshahi Shaheb Bazar",
        "Shaheb Bazar area",
        "Shaheb Bazar",
        "01XXXXXXX51 (sample)",
        24.3745,
        88.6042,
        "08:00-22:00 daily",
        city="Rajshahi",
    ),
    _sample_pharmacy(
        "Rajshahi Laxmipur",
        "Laxmipur intersection area",
        "Laxmipur",
        "01XXXXXXX52 (sample)",
        24.3666,
        88.6094,
        "09:00-22:00 daily",
        city="Rajshahi",
    ),
    _sample_pharmacy(
        "Rajshahi Court Station",
        "Court station area",
        "Court Station",
        "01XXXXXXX53 (sample)",
        24.3653,
        88.5937,
        "08:00-23:00 daily",
        city="Rajshahi",
    ),
    _sample_pharmacy(
        "Khulna Dakbangla",
        "Dakbangla intersection",
        "Dakbangla",
        "01XXXXXXX54 (sample)",
        22.8456,
        89.5403,
        "08:00-22:00 daily",
        city="Khulna",
    ),
    _sample_pharmacy(
        "Khulna Sonadanga",
        "Sonadanga bus terminal area",
        "Sonadanga",
        "01XXXXXXX55 (sample)",
        22.8181,
        89.5507,
        "09:00-22:00 daily",
        city="Khulna",
    ),
    _sample_pharmacy(
        "Khulna Khalishpur",
        "Khalishpur commercial area",
        "Khalishpur",
        "01XXXXXXX56 (sample)",
        22.8371,
        89.5360,
        "08:00-23:00 daily",
        city="Khulna",
    ),
    _sample_pharmacy(
        "Gazipur Chowrasta",
        "Gazipur Chowrasta",
        "Gazipur Chowrasta",
        "01XXXXXXX57 (sample)",
        23.9999,
        90.4203,
        "08:00-22:00 daily",
        city="Gazipur",
    ),
    _sample_pharmacy(
        "Gazipur Board Bazar",
        "Board Bazar area",
        "Board Bazar",
        "01XXXXXXX58 (sample)",
        24.0030,
        90.3944,
        "09:00-22:00 daily",
        city="Gazipur",
    ),
    _sample_pharmacy(
        "Gazipur Tongi Station",
        "Tongi railway station area",
        "Tongi",
        "01XXXXXXX59 (sample)",
        23.8926,
        90.4058,
        "08:00-23:00 daily",
        city="Gazipur",
    ),
    _sample_pharmacy(
        "Narayanganj Chashara",
        "Chashara circle area",
        "Chashara",
        "01XXXXXXX60 (sample)",
        23.6238,
        90.5000,
        "08:00-22:00 daily",
        city="Narayanganj",
    ),
    _sample_pharmacy(
        "Narayanganj Deobhog",
        "Deobhog area",
        "Deobhog",
        "01XXXXXXX61 (sample)",
        23.6158,
        90.4990,
        "09:00-22:00 daily",
        city="Narayanganj",
    ),
    _sample_pharmacy(
        "Narayanganj Fatullah",
        "Fatullah bus stand area",
        "Fatullah",
        "01XXXXXXX62 (sample)",
        23.6330,
        90.4841,
        "08:00-23:00 daily",
        city="Narayanganj",
    ),
]


async def seed_pharmacies(db: AsyncSession) -> None:
    all_names = {
        name
        for pharmacy_data in SAMPLE_PHARMACIES
        for name in (pharmacy_data["name"], pharmacy_data["legacy_name"])
        if name
    }
    existing_result = await db.execute(
        select(Pharmacy).where(Pharmacy.name.in_(all_names))
    )
    existing_by_name = {
        pharmacy.name: pharmacy for pharmacy in existing_result.scalars().all()
    }

    for pharmacy_data in SAMPLE_PHARMACIES:
        legacy_name = pharmacy_data["legacy_name"]
        pharmacy = existing_by_name.get(pharmacy_data["name"])
        if pharmacy is None and legacy_name:
            pharmacy = existing_by_name.get(legacy_name)
        persisted_data = {
            key: value
            for key, value in pharmacy_data.items()
            if key != "legacy_name"
        }
        location = from_shape(
            Point(
                pharmacy_data["longitude"],
                pharmacy_data["latitude"],
            ),
            srid=4326,
        )

        if pharmacy is None:
            db.add(
                Pharmacy(
                    id=uuid.uuid4(),
                    **persisted_data,
                    location=location,
                )
            )
            print(f"Sample data: added pharmacy {pharmacy_data['name']}")
            continue

        if pharmacy.owner_id is not None:
            print(
                "Sample data: preserving registered pharmacy "
                f"{pharmacy.name}"
            )
            continue

        for field, value in persisted_data.items():
            setattr(pharmacy, field, value)
        pharmacy.location = location
        existing_by_name[pharmacy_data["name"]] = pharmacy
        if legacy_name:
            existing_by_name.pop(legacy_name, None)
        print(f"Sample data: refreshed pharmacy {pharmacy_data['name']}")

    await db.commit()
    print(
        "Sample data pharmacy seeding complete: "
        f"{len(SAMPLE_PHARMACIES)} pharmacies processed."
    )


async def run_seeder():
    async with AsyncSessionLocal() as db:
        await seed_pharmacies(db)


if __name__ == "__main__":
    asyncio.run(run_seeder())
