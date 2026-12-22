"""List approved doctors for patients and link bookings to their queue."""

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql


revision = "i3d4e5f6a7b8"
down_revision = "h2c3d4e5f6a7"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column(
        "demo_doctors",
        sa.Column("doctor_profile_id", postgresql.UUID(as_uuid=True), nullable=True),
    )
    op.add_column(
        "demo_doctors",
        sa.Column(
            "is_listed", sa.Boolean(), server_default=sa.true(), nullable=False
        ),
    )
    op.create_unique_constraint(
        "uq_demo_doctors_doctor_profile_id", "demo_doctors", ["doctor_profile_id"]
    )
    op.create_foreign_key(
        "fk_demo_doctors_doctor_profile_id",
        "demo_doctors",
        "doctor_profiles",
        ["doctor_profile_id"],
        ["id"],
        ondelete="RESTRICT",
    )
    op.add_column("doctor_profiles", sa.Column("latitude", sa.Float(), nullable=True))
    op.add_column("doctor_profiles", sa.Column("longitude", sa.Float(), nullable=True))
    op.add_column(
        "doctor_appointments",
        sa.Column("booking_id", postgresql.UUID(as_uuid=True), nullable=True),
    )
    op.create_unique_constraint(
        "uq_doctor_appointments_booking_id", "doctor_appointments", ["booking_id"]
    )
    op.create_foreign_key(
        "fk_doctor_appointments_booking_id",
        "doctor_appointments",
        "design_appointments",
        ["booking_id"],
        ["id"],
        ondelete="SET NULL",
    )


def downgrade() -> None:
    # Hidden and linked rows stay, because appointments may refer to them.
    op.drop_constraint(
        "fk_doctor_appointments_booking_id", "doctor_appointments", type_="foreignkey"
    )
    op.drop_constraint(
        "uq_doctor_appointments_booking_id", "doctor_appointments", type_="unique"
    )
    op.drop_column("doctor_appointments", "booking_id")
    op.drop_column("doctor_profiles", "longitude")
    op.drop_column("doctor_profiles", "latitude")
    op.drop_constraint(
        "fk_demo_doctors_doctor_profile_id", "demo_doctors", type_="foreignkey"
    )
    op.drop_constraint(
        "uq_demo_doctors_doctor_profile_id", "demo_doctors", type_="unique"
    )
    op.drop_column("demo_doctors", "is_listed")
    op.drop_column("demo_doctors", "doctor_profile_id")
