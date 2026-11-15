from fastapi import APIRouter, Depends, Query
from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.schemas.pharmacy import NearbyPharmacyResponse, PharmacyResponse

router = APIRouter(prefix="/pharmacies", tags=["Pharmacies"])


@router.get("/nearby", response_model=NearbyPharmacyResponse)
async def find_nearby_pharmacies(
    lat: float = Query(..., description="User latitude"),
    lng: float = Query(..., description="User longitude"),
    radius_km: float = Query(5.0, gt=0, description="Search radius in kilometers"),
    db: AsyncSession = Depends(get_db),
) -> NearbyPharmacyResponse:
    radius_meters = radius_km * 1000
    query = text(
        """
        SELECT
            id,
            name,
            address,
            area,
            city,
            phone,
            is_active,
            is_verified,
            latitude,
            longitude,
            ST_Distance(
                location::geography,
                ST_SetSRID(ST_MakePoint(:lng, :lat), 4326)::geography
            ) / 1000 AS distance_km
        FROM pharmacies
        WHERE is_active = true
          AND ST_DWithin(
              location::geography,
              ST_SetSRID(ST_MakePoint(:lng, :lat), 4326)::geography,
              :radius_meters
          )
        ORDER BY distance_km ASC
        """
    )
    result = await db.execute(
        query,
        {
            "lat": lat,
            "lng": lng,
            "radius_meters": radius_meters,
        },
    )
    pharmacies = [
        PharmacyResponse.model_validate(dict(row))
        for row in result.mappings().all()
    ]

    return NearbyPharmacyResponse(
        total=len(pharmacies),
        pharmacies=pharmacies,
        data_label="Sample data",
    )
