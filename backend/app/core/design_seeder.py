import uuid
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from app.models.design_batch2 import DemoDoctor, DemoNotification


async def seed_design_batch2(db: AsyncSession) -> None:
    result = await db.execute(select(DemoDoctor))
    if result.scalars().first() is None:
        db.add_all([
            DemoDoctor(id=uuid.uuid4(), name="ডা. নমুনা ইসলাম", specialty="সাধারণ", hospital="নমুনা মেডিকেল", experience_years=12, rating=48, fee=800, distance_km=12, available=True),
            DemoDoctor(id=uuid.uuid4(), name="ডা. নমুনা বেগম", specialty="সাধারণ স্ত্রীরোগ", hospital="নমুনা হাসপাতাল", experience_years=10, rating=47, fee=1000, distance_km=24, available=True),
            DemoDoctor(id=uuid.uuid4(), name="ডা. নমুনা হাসান", specialty="শিশু", hospital="নমুনা চাইল্ড কেয়ার", experience_years=8, rating=46, fee=600, distance_km=31, available=False),
        ])
    notification_result = await db.execute(select(DemoNotification))
    if notification_result.scalars().first() is None:
        db.add_all([
            DemoNotification(id=uuid.uuid4(), title="অ্যাপয়েন্টমেন্ট রিমাইন্ডার", message="আপনার নমুনা ভিডিও পরামর্শ আগামীকাল।", category="appointment", time_label="2 hours"),
            DemoNotification(id=uuid.uuid4(), title="স্বাস্থ্য সতর্কতা", message="নমুনা ডেটা: ডেঙ্গু প্রতিরোধে মশার উপদ্রব কমান।", category="health", time_label="আজ"),
        ])
    await db.commit()
