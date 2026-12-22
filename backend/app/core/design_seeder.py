import uuid
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from app.models.design_batch2 import DemoDoctor


async def seed_design_batch2(db: AsyncSession) -> None:
    result = await db.execute(
        select(DemoDoctor).where(DemoDoctor.doctor_profile_id.is_(None))
    )
    first_doctor = result.scalars().first()
    if first_doctor is None:
        db.add_all([
            DemoDoctor(id=uuid.uuid4(), name="ডা. নমুনা ইসলাম", specialty="সাধারণ", hospital="নমুনা মেডিকেল", experience_years=12, rating=48, fee=800, distance_km=12, latitude=23.741, longitude=90.380, available=True),
            DemoDoctor(id=uuid.uuid4(), name="ডা. নমুনা বেগম", specialty="সাধারণ স্ত্রীরোগ", hospital="নমুনা হাসপাতাল", experience_years=10, rating=47, fee=1000, distance_km=24, latitude=23.750, longitude=90.365, available=True),
            DemoDoctor(id=uuid.uuid4(), name="ডা. নমুনা হাসান", specialty="শিশু", hospital="নমুনা চাইল্ড কেয়ার", experience_years=8, rating=46, fee=600, distance_km=31, latitude=23.760, longitude=90.394, available=False),
        ])
    else:
        result = await db.execute(
            select(DemoDoctor)
            .where(DemoDoctor.doctor_profile_id.is_(None))
            .order_by(DemoDoctor.distance_km)
        )
        doctors = result.scalars().all()
        sample_locations = (
            (23.741, 90.380),
            (23.750, 90.365),
            (23.760, 90.394),
        )
        for doctor, (latitude, longitude) in zip(doctors, sample_locations):
            if doctor.latitude is None or doctor.longitude is None:
                doctor.latitude = latitude
                doctor.longitude = longitude
    await db.commit()
