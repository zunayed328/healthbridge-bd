"""Chooses which pharmacies hear about an SOS alert."""

import math

from sqlalchemy import Float, cast, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.geo import haversine_km
from app.models.pharmacy import Pharmacy

MAX_PHARMACIES = 3
MAX_DISTANCE_KM = 25
_CANDIDATES = 25


def parse_coordinates(
    latitude: str | float | None, longitude: str | float | None
) -> tuple[float, float] | None:
    """Usable coordinates, or None: a bad value must never block an SOS."""
    try:
        position = float(latitude), float(longitude)
    except (TypeError, ValueError):
        return None
    if not all(map(math.isfinite, position)):
        return None
    if abs(position[0]) > 90 or abs(position[1]) > 180 or position == (0.0, 0.0):
        return None
    return position


def pharmacy_distance_km(
    position: tuple[float, float] | None, pharmacy: Pharmacy
) -> float | None:
    if position is None or pharmacy.latitude is None or pharmacy.longitude is None:
        return None
    return round(
        haversine_km(*position, float(pharmacy.latitude), float(pharmacy.longitude)),
        2,
    )


async def nearest_pharmacies(
    db: AsyncSession, position: tuple[float, float] | None
) -> list[tuple[Pharmacy, float | None]]:
    """Up to three pharmacies, nearest first.

    A pharmacy whose owner uses the app can answer the alert, so those are
    chosen before the ones that can only be phoned.
    """
    query = select(Pharmacy).where(Pharmacy.is_active.is_(True))
    if position is None:
        rows = (
            await db.execute(
                query.order_by(
                    Pharmacy.owner_id.is_(None), Pharmacy.name, Pharmacy.id
                ).limit(MAX_PHARMACIES)
            )
        ).scalars().all()
        return [(pharmacy, None) for pharmacy in rows]

    latitude, longitude = position
    # Flat-earth distance is accurate enough to shortlist nearby rows.
    north = cast(Pharmacy.latitude, Float) - latitude
    east = (cast(Pharmacy.longitude, Float) - longitude) * math.cos(
        math.radians(latitude)
    )
    located = query.where(
        Pharmacy.latitude.is_not(None), Pharmacy.longitude.is_not(None)
    ).order_by(north * north + east * east)
    found: dict = {}
    for has_owner in (True, False):
        rows = (
            await db.execute(
                located.where(
                    Pharmacy.owner_id.is_not(None)
                    if has_owner
                    else Pharmacy.owner_id.is_(None)
                ).limit(_CANDIDATES)
            )
        ).scalars().all()
        ranked = sorted(
            (
                (pharmacy, pharmacy_distance_km(position, pharmacy))
                for pharmacy in rows
            ),
            key=lambda item: item[1],
        )
        for pharmacy, distance in ranked:
            if distance <= MAX_DISTANCE_KM and len(found) < MAX_PHARMACIES:
                found[pharmacy.id] = (pharmacy, distance)
    return sorted(found.values(), key=lambda item: item[1])
