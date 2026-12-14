from pydantic import BaseModel, Field
from typing import Optional
import uuid


class MedicineCreate(BaseModel):
    brand_name: str
    generic_name: str
    manufacturer: Optional[str] = None
    strength: Optional[str] = None
    dosage_form: Optional[str] = None
    barcode: Optional[str] = None
    mrp: Optional[float] = None
    description: Optional[str] = None
    requires_prescription: bool = False


class MedicineResponse(BaseModel):
    id: uuid.UUID
    brand_name: str
    generic_name: str
    manufacturer: Optional[str] = None
    strength: Optional[str] = None
    dosage_form: Optional[str] = None
    barcode: Optional[str] = None
    mrp: Optional[float] = None
    indications: Optional[str] = None
    data_label: str = "Sample data"
    requires_prescription: bool
    is_active: bool

    model_config = {"from_attributes": True}


class MedicineDetailResponse(MedicineResponse):
    alternatives: list[MedicineResponse] = Field(default_factory=list)
    alternatives_total: int = 0
    alternatives_limit: int = 20
    alternatives_offset: int = 0


class AlternativePharmacyResponse(BaseModel):
    pharmacy_id: uuid.UUID
    pharmacy_name: str
    pharmacy_address: Optional[str] = None
    phone: Optional[str] = None
    opening_hours: Optional[str] = None
    stock_status: str
    stock_status_label: str
    quantity: int
    price_per_unit: Optional[float] = None
    distance_km: Optional[float] = None
    latitude: Optional[float] = None
    longitude: Optional[float] = None


class MedicineAlternativeResponse(MedicineResponse):
    pharmacy_availability: list[AlternativePharmacyResponse] = Field(
        default_factory=list
    )


class MedicineAlternativesResponse(BaseModel):
    medicine_id: uuid.UUID
    generic_name: str
    dosage_form: Optional[str] = None
    alternatives: list[MedicineAlternativeResponse]
    total: int
    limit: int
    offset: int
    data_label: str = "Sample data"


class MedicineSearchResponse(BaseModel):
    total: int
    medicines: list[MedicineResponse]
    data_label: str
    limit: int = 20
    offset: int = 0
