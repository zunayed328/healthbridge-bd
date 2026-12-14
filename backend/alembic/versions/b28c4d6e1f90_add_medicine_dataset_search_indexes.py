"""Add source catalog identifiers and medicine search indexes."""

from alembic import op
import sqlalchemy as sa

revision = "b28c4d6e1f90"
down_revision = "f03b8a4c7d21"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column(
        "medicine_catalog",
        sa.Column("source_brand_id", sa.String(length=64), nullable=True),
    )
    op.create_index(
        "ix_medicine_catalog_source_brand_id",
        "medicine_catalog",
        ["source_brand_id"],
        unique=True,
    )
    op.execute("CREATE EXTENSION IF NOT EXISTS pg_trgm")
    op.execute(
        """
        CREATE INDEX ix_medicine_catalog_brand_trgm
        ON medicine_catalog USING gin (brand_name gin_trgm_ops)
        WHERE is_active = TRUE
        """
    )
    op.execute(
        """
        CREATE INDEX ix_medicine_catalog_generic_trgm
        ON medicine_catalog USING gin (generic_name gin_trgm_ops)
        WHERE is_active = TRUE
        """
    )
    op.execute(
        """
        CREATE INDEX ix_medicine_catalog_manufacturer_trgm
        ON medicine_catalog USING gin (manufacturer gin_trgm_ops)
        WHERE is_active = TRUE
        """
    )
    op.execute(
        """
        CREATE INDEX ix_medicine_catalog_generic_form_price
        ON medicine_catalog (
            lower(generic_name),
            lower(dosage_form),
            mrp,
            brand_name
        )
        WHERE is_active = TRUE
        """
    )


def downgrade() -> None:
    op.execute("DROP INDEX IF EXISTS ix_medicine_catalog_generic_form_price")
    op.execute("DROP INDEX IF EXISTS ix_medicine_catalog_manufacturer_trgm")
    op.execute("DROP INDEX IF EXISTS ix_medicine_catalog_generic_trgm")
    op.execute("DROP INDEX IF EXISTS ix_medicine_catalog_brand_trgm")
    op.drop_index(
        "ix_medicine_catalog_source_brand_id",
        table_name="medicine_catalog",
    )
    op.drop_column("medicine_catalog", "source_brand_id")
