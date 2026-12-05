"""Add pharmacy assignment to orders and daily order analytics."""

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql


revision = "f03b8a4c7d21"
down_revision = "a391b6c8d201"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column(
        "pharmacies",
        sa.Column("opening_hours", sa.String(length=255), nullable=True),
    )
    op.add_column(
        "medicine_orders",
        sa.Column("pharmacy_id", postgresql.UUID(as_uuid=True), nullable=True),
    )
    op.create_foreign_key(
        "fk_medicine_orders_pharmacy_id_pharmacies",
        "medicine_orders",
        "pharmacies",
        ["pharmacy_id"],
        ["id"],
        ondelete="SET NULL",
    )
    op.create_index(
        "ix_medicine_orders_pharmacy_id",
        "medicine_orders",
        ["pharmacy_id"],
        unique=False,
    )
    op.add_column(
        "pharmacy_daily_metrics",
        sa.Column("orders", sa.Integer(), server_default="0", nullable=False),
    )


def downgrade() -> None:
    op.drop_column("pharmacy_daily_metrics", "orders")
    op.drop_column("pharmacies", "opening_hours")
    op.drop_index("ix_medicine_orders_pharmacy_id", table_name="medicine_orders")
    op.drop_constraint(
        "fk_medicine_orders_pharmacy_id_pharmacies",
        "medicine_orders",
        type_="foreignkey",
    )
    op.drop_column("medicine_orders", "pharmacy_id")
