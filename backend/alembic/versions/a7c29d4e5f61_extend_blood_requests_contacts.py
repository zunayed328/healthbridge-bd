"""Extend blood requests with requester and donor contact fields.

Revision ID: a7c29d4e5f61
Revises: 9e2f3a4b5c6d
Create Date: 2026-11-28
"""

from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

revision: str = "a7c29d4e5f61"
down_revision: Union[str, None] = "9e2f3a4b5c6d"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column(
        "blood_requests", sa.Column("requester_name", sa.String(255), nullable=True)
    )
    op.add_column(
        "blood_requests", sa.Column("requester_phone", sa.String(30), nullable=True)
    )
    op.add_column(
        "blood_requests", sa.Column("hospital", sa.String(255), nullable=True)
    )
    op.add_column(
        "blood_requests",
        sa.Column("units_needed", sa.Integer(), server_default="1", nullable=False),
    )
    op.add_column(
        "blood_requests",
        sa.Column(
            "donor_user_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("users.id"),
            nullable=True,
        ),
    )
    op.add_column(
        "blood_requests", sa.Column("donor_name", sa.String(255), nullable=True)
    )
    op.add_column(
        "blood_requests", sa.Column("donor_phone", sa.String(30), nullable=True)
    )


def downgrade() -> None:
    op.drop_column("blood_requests", "donor_phone")
    op.drop_column("blood_requests", "donor_name")
    op.drop_column("blood_requests", "donor_user_id")
    op.drop_column("blood_requests", "units_needed")
    op.drop_column("blood_requests", "hospital")
    op.drop_column("blood_requests", "requester_phone")
    op.drop_column("blood_requests", "requester_name")
