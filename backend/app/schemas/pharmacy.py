from typing import Optional
from uuid import UUID

from pydantic import BaseModel


class PharmacyResponse(BaseModel):
    id: UUID
    name: str
    address: Optional[str]
    area: Optional[str]
    city: str
    phone: Optional[str]
    is_active: bool
    is_verified: bool
    distance_km: Optional[float] = None

    model_config = {"from_attributes": True}


class NearbyPharmacyResponse(BaseModel):
    total: int
    pharmacies: list[PharmacyResponse]
