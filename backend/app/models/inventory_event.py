"""
Inventory Event Model
Tracks every stock change for audit and analytics purposes.
Each update to pharmacy inventory creates one event record.
"""

import uuid
from datetime import datetime

from sqlalchemy import Column, DateTime, ForeignKey, Integer, Numeric, String, Text
from sqlalchemy.dialects.postgresql import UUID

from app.models.base import Base


class InventoryEvent(Base):
    __tablename__ = "inventory_events"

    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    pharmacy_id = Column(
        UUID(as_uuid=True),
        ForeignKey("pharmacies.id", ondelete="CASCADE"),
        nullable=False,
        index=True,
    )
    medicine_id = Column(
        UUID(as_uuid=True),
        ForeignKey("medicine_catalog.id", ondelete="CASCADE"),
        nullable=False,
        index=True,
    )
    event_type = Column(String(50), nullable=False)
    quantity_before = Column(Integer, nullable=True)
    quantity_after = Column(Integer, nullable=True)
    stock_status = Column(String(20), nullable=False, default="unknown")
    price_at_event = Column(Numeric(10, 2), nullable=True)
    updated_by = Column(UUID(as_uuid=True), nullable=True)
    update_source = Column(String(50), default="manual")
    notes = Column(Text, nullable=True)
    created_at = Column(
        DateTime, default=datetime.utcnow, nullable=False, index=True
    )

    def __repr__(self):
        return (
            f"<InventoryEvent pharmacy={self.pharmacy_id} "
            f"medicine={self.medicine_id} type={self.event_type}>"
        )
