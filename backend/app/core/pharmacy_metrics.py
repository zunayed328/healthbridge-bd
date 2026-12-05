from datetime import datetime, timezone
from uuid import UUID, uuid4

from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.owner_features import PharmacyDailyMetric


async def increment_pharmacy_metric(
    db: AsyncSession,
    pharmacy_id: UUID,
    metric: str,
) -> None:
    if metric not in {"views", "searches", "orders", "sos"}:
        raise ValueError(f"Unsupported pharmacy metric: {metric}")

    values = {
        "id": uuid4(),
        "pharmacy_id": pharmacy_id,
        "day": datetime.now(timezone.utc).date(),
        "views": 0,
        "searches": 0,
        "orders": 0,
        "sos": 0,
    }
    values[metric] = 1
    statement = insert(PharmacyDailyMetric).values(**values)
    statement = statement.on_conflict_do_update(
        index_elements=["pharmacy_id", "day"],
        set_={
            metric: getattr(PharmacyDailyMetric, metric) + 1,
            "updated_at": datetime.now(timezone.utc),
        },
    )
    await db.execute(statement)
