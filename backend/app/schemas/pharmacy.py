from typing import Literal, Optional

from pydantic import BaseModel, Field, field_validator


class PharmacyResponse(BaseModel):
    id: str
    name: str
    address: Optional[str]
    road_address: Optional[str] = None
    area: Optional[str]
    city: Optional[str] = None
    phone: Optional[str]
    is_active: bool
    is_verified: bool
    latitude: Optional[float] = None
    longitude: Optional[float] = None
    distance_km: Optional[float] = None
    source: Literal["partner", "sample", "unverified_osm"] = "sample"
    status_badge: str = "Sample data"

    model_config = {"from_attributes": True}


class NearbyPharmacyResponse(BaseModel):
    total: int
    pharmacies: list[PharmacyResponse]
    data_label: str


class MyPharmacyCreate(BaseModel):
    name: str = Field(min_length=1, max_length=255)
    address: str = Field(min_length=1, max_length=1000)
    area: str = Field(min_length=1, max_length=100)
    city: str = Field(min_length=1, max_length=100)
    dgda_license_number: str = Field(min_length=1, max_length=100)
    phone: str = Field(min_length=1, max_length=20)
    opening_hours: str = Field(min_length=1, max_length=255)
    latitude: float = Field(ge=-90, le=90)
    longitude: float = Field(ge=-180, le=180)

    @field_validator(
        "name",
        "address",
        "area",
        "city",
        "dgda_license_number",
        "phone",
        "opening_hours",
    )
    @classmethod
    def strip_required_text(cls, value: str) -> str:
        value = value.strip()
        if not value:
            raise ValueError("Field must not be blank")
        return value


class MyPharmacyResponse(BaseModel):
    id: str
    name: str
    address: str
    area: str
    city: str
    dgda_license_number: str
    phone: str
    opening_hours: str
    latitude: float | None = None
    longitude: float | None = None
    is_verified: bool
