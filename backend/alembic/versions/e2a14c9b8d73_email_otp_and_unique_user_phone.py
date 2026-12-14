"""Add persistent email OTP state and unique user phone numbers."""

from alembic import op
import sqlalchemy as sa

revision = "e2a14c9b8d73"
down_revision = "d8e741b2c903"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column(
        "users",
        sa.Column("email_otp_hash", sa.String(length=64), nullable=True),
    )
    op.add_column(
        "users",
        sa.Column("email_otp_expires_at", sa.DateTime(timezone=True), nullable=True),
    )
    op.add_column(
        "users",
        sa.Column("email_otp_last_sent_at", sa.DateTime(timezone=True), nullable=True),
    )
    op.add_column(
        "users",
        sa.Column(
            "email_otp_attempts",
            sa.Integer(),
            nullable=False,
            server_default="0",
        ),
    )
    op.create_index(
        "ix_users_phone_number",
        "users",
        ["phone_number"],
        unique=True,
    )


def downgrade() -> None:
    op.drop_index("ix_users_phone_number", table_name="users")
    op.drop_column("users", "email_otp_attempts")
    op.drop_column("users", "email_otp_last_sent_at")
    op.drop_column("users", "email_otp_expires_at")
    op.drop_column("users", "email_otp_hash")
