"""Add sample doctor coordinates and per-user stock notifications."""

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

revision = "d14a68b95f30"
down_revision = "c82f41a795d3"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.execute(
        """
        DELETE FROM notification_reads
        WHERE notification_id IN (
            SELECT id FROM design_notifications WHERE user_id IS NULL
        )
        """
    )
    op.execute("DELETE FROM design_notifications WHERE user_id IS NULL")
    op.alter_column(
        "design_notifications",
        "user_id",
        existing_type=postgresql.UUID(as_uuid=True),
        nullable=False,
    )
    op.add_column("demo_doctors", sa.Column("latitude", sa.Float(), nullable=True))
    op.add_column("demo_doctors", sa.Column("longitude", sa.Float(), nullable=True))
    op.create_table(
        "notify_me_requests",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column(
            "user_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("users.id"),
            nullable=False,
        ),
        sa.Column(
            "medicine_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("medicine_catalog.id"),
            nullable=False,
        ),
        sa.Column(
            "is_active",
            sa.Boolean(),
            server_default=sa.text("true"),
            nullable=False,
        ),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.UniqueConstraint(
            "user_id",
            "medicine_id",
            name="uq_notify_me_user_medicine",
        ),
    )


def downgrade() -> None:
    op.drop_table("notify_me_requests")
    op.drop_column("demo_doctors", "longitude")
    op.drop_column("demo_doctors", "latitude")
    op.alter_column(
        "design_notifications",
        "user_id",
        existing_type=postgresql.UUID(as_uuid=True),
        nullable=True,
    )
