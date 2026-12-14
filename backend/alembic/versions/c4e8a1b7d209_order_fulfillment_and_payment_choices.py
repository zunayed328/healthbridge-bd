"""Add order fulfillment and payment choices."""

from alembic import op
import sqlalchemy as sa


revision = "c4e8a1b7d209"
down_revision = "f4b3a8219d60"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column(
        "medicine_orders",
        sa.Column(
            "delivery_method",
            sa.String(length=20),
            server_default="delivery",
            nullable=False,
        ),
    )
    op.add_column(
        "medicine_orders",
        sa.Column("delivery_address", sa.String(length=500), nullable=True),
    )
    op.add_column(
        "medicine_orders",
        sa.Column(
            "payment_method",
            sa.String(length=20),
            server_default="sslcommerz",
            nullable=False,
        ),
    )


def downgrade() -> None:
    op.drop_column("medicine_orders", "delivery_address")
    op.drop_column("medicine_orders", "payment_method")
    op.drop_column("medicine_orders", "delivery_method")
