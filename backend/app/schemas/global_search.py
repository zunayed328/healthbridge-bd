import uuid

from pydantic import BaseModel


class GlobalSearchCounts(BaseModel):
    doctors: int
    medicines: int
    pharmacies: int


class GlobalSearchDoctor(BaseModel):
    id: uuid.UUID
    name: str
    specialty: str
    hospital: str
    experience_years: int
    rating: float | None = None
    is_verified: bool = False
    fee: int
    available: bool
    latitude: float | None
    longitude: float | None
    distance_km: float | None
    data_label: str = "Sample data"


class GlobalSearchMedicine(BaseModel):
    id: uuid.UUID
    brand_name: str
    generic_name: str
    manufacturer: str | None
    strength: str | None
    dosage_form: str | None
    mrp: float | None
    indications: str | None = None
    requires_prescription: bool
    data_label: str = "Sample data"


class GlobalSearchPharmacy(BaseModel):
    id: uuid.UUID
    name: str
    area: str | None
    address: str | None
    latitude: float | None
    longitude: float | None
    distance_km: float | None
    data_label: str = "Sample data"


class GlobalSearchResponse(BaseModel):
    query: str
    counts: GlobalSearchCounts
    doctors: list[GlobalSearchDoctor]
    medicines: list[GlobalSearchMedicine]
    pharmacies: list[GlobalSearchPharmacy]
    data_label: str = "Sample data"
