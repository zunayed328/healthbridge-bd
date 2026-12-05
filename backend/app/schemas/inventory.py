"""
Inventory Schemas
Request and response models for pharmacy inventory management.
Stock freshness is shown on every response.
"""

from datetime import datetime
from enum import Enum
from typing import Optional
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field


class StockStatus(str, Enum):
    IN_STOCK = "in_stock"
    LOW_STOCK = "low_stock"
    OUT_OF_STOCK = "out_of_stock"
    UNKNOWN = "unknown"


class StockStatusInfo(BaseModel):
    status: StockStatus
    label: str
    color: str
    icon: str


STOCK_STATUS_MAP = {
    StockStatus.IN_STOCK: StockStatusInfo(
        status=StockStatus.IN_STOCK, label="In Stock", color="green", icon="🟢"
    ),
    StockStatus.LOW_STOCK: StockStatusInfo(
        status=StockStatus.LOW_STOCK, label="Low Stock", color="orange", icon="🟡"
    ),
    StockStatus.OUT_OF_STOCK: StockStatusInfo(
        status=StockStatus.OUT_OF_STOCK,
        label="Out of Stock",
        color="red",
        icon="🔴",
    ),
    StockStatus.UNKNOWN: StockStatusInfo(
        status=StockStatus.UNKNOWN,
        label="Status Unknown",
        color="grey",
        icon="⚫",
    ),
}


class MedicineInInventory(BaseModel):
    id: UUID
    brand_name: str
    generic_name: str
    strength: Optional[str] = None
    dosage_form: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class InventoryItemResponse(BaseModel):
    id: UUID
    pharmacy_id: UUID
    medicine_id: UUID
    medicine: Optional[MedicineInInventory] = None
    stock_status: str
    stock_status_label: str
    stock_status_icon: str
    stock_status_color: str
    quantity: Optional[int] = None
    price_per_unit: Optional[float] = None
    notes: Optional[str] = None
    last_updated: datetime
    freshness_label: str

    model_config = ConfigDict(from_attributes=True)


class PharmacyInventoryListResponse(BaseModel):
    pharmacy_id: UUID
    pharmacy_name: str
    total_items: int
    in_stock_count: int
    low_stock_count: int
    out_of_stock_count: int
    unknown_count: int
    items: list[InventoryItemResponse]
    last_any_update: Optional[datetime] = None

    model_config = ConfigDict(from_attributes=True)


class InventoryUpdateRequest(BaseModel):
    medicine_id: UUID
    stock_status: StockStatus
    quantity: Optional[int] = Field(default=None, ge=0)
    price_per_unit: Optional[float] = Field(default=None, ge=0)
    notes: Optional[str] = None
    update_source: str = "manual"


class InventoryUpdateResponse(BaseModel):
    success: bool
    message: str
    inventory_id: UUID
    medicine_id: UUID
    stock_status: str
    stock_status_icon: str
    quantity: Optional[int] = None
    price_per_unit: Optional[float] = None
    last_updated: datetime

    model_config = ConfigDict(from_attributes=True)


class InventoryEventResponse(BaseModel):
    id: UUID
    event_type: str
    stock_status: str
    quantity_before: Optional[int] = None
    quantity_after: Optional[int] = None
    update_source: str
    notes: Optional[str] = None
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)
