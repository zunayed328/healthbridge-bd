"""Add pharmacy onboarding fields and one-profile-per-owner index."""

from alembic import op
import sqlalchemy as sa

revision = "c6a9e31f8042"
down_revision = "b28c4d6e1f90"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column(
        "pharmacies",
        sa.Column("dgda_license_number", sa.String(length=100), nullable=True),
    )
    op.create_index(
        "uq_pharmacies_owner_id",
        "pharmacies",
        ["owner_id"],
        unique=True,
        postgresql_where=sa.text("owner_id IS NOT NULL"),
    )


def downgrade() -> None:
    op.drop_index("uq_pharmacies_owner_id", table_name="pharmacies")
    op.drop_column("pharmacies", "dgda_license_number")
