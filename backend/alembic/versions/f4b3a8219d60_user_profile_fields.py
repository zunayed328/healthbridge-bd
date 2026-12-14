"""Add profile and avatar fields to users."""

from alembic import op
import sqlalchemy as sa

revision = "f4b3a8219d60"
down_revision = "e2a14c9b8d73"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column("users", sa.Column("address", sa.Text(), nullable=True))
    op.add_column("users", sa.Column("blood_group", sa.String(length=10), nullable=True))
    op.add_column("users", sa.Column("allergies", sa.Text(), nullable=True))
    op.add_column(
        "users", sa.Column("emergency_contact", sa.String(length=30), nullable=True)
    )
    op.add_column("users", sa.Column("avatar_url", sa.String(length=500), nullable=True))


def downgrade() -> None:
    op.drop_column("users", "avatar_url")
    op.drop_column("users", "emergency_contact")
    op.drop_column("users", "allergies")
    op.drop_column("users", "blood_group")
    op.drop_column("users", "address")
