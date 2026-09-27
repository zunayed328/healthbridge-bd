"""
Suspicious Medicine Report Model
Stores community reports of suspicious/fake medicine packages.
These reports are used as risk signals in scanner results.
"""

import uuid
from datetime import datetime
from sqlalchemy import Column, String, Text, DateTime, Boolean
from sqlalchemy.dialects.postgresql import UUID
from app.models.base import Base


class SuspiciousReport(Base):
    __tablename__ = "suspicious_reports"

    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)

    # What was reported
    barcode = Column(String(100), nullable=False, index=True)
    medicine_name = Column(String(255), nullable=True)

    # Report details
    report_reason = Column(String(100), nullable=False)
    # Reasons: price_mismatch | packaging_issue | wrong_smell_color |
    #          suspected_fake | batch_mismatch | other

    description = Column(Text, nullable=True)

    # Location info (optional - where was this found)
    pharmacy_name = Column(String(255), nullable=True)
    location_area = Column(String(255), nullable=True)

    # Reporter (anonymous allowed)
    reporter_id = Column(UUID(as_uuid=True), nullable=True)
    is_anonymous = Column(Boolean, default=True)

    # Admin review
    is_reviewed = Column(Boolean, default=False)
    is_confirmed_suspicious = Column(Boolean, default=False)
    reviewed_by = Column(UUID(as_uuid=True), nullable=True)
    reviewed_at = Column(DateTime, nullable=True)
    admin_notes = Column(Text, nullable=True)

    # Metadata
    created_at = Column(DateTime, default=datetime.utcnow, nullable=False)
    updated_at = Column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)

    def __repr__(self):
        return f"<SuspiciousReport barcode={self.barcode} reason={self.report_reason}>"
