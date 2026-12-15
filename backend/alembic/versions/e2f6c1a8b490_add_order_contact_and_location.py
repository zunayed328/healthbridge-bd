"""Add order contact and delivery location."""

from alembic import op
import sqlalchemy as sa


revision = "e2f6c1a8b490"
down_revision = "c4e8a1b7d209"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column(
        "medicine_orders",
        sa.Column("contact_phone", sa.String(length=20), nullable=True),
    )
    op.add_column(
        "medicine_orders",
        sa.Column("latitude", sa.Numeric(10, 8), nullable=True),
    )
    op.add_column(
        "medicine_orders",
        sa.Column("longitude", sa.Numeric(11, 8), nullable=True),
    )


def downgrade() -> None:
    op.drop_column("medicine_orders", "longitude")
    op.drop_column("medicine_orders", "latitude")
    op.drop_column("medicine_orders", "contact_phone")
