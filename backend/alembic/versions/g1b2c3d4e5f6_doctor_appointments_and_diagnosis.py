"""Add doctor appointments, profile experience, and prescription diagnosis."""

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql


revision = "g1b2c3d4e5f6"
down_revision = "e2f6c1a8b490"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column(
        "doctor_profiles",
        sa.Column(
            "experience_years",
            sa.Integer(),
            nullable=False,
            server_default="8",
        ),
    )
    op.add_column(
        "prescriptions",
        sa.Column("diagnosis", sa.Text(), nullable=True),
    )
    op.create_table(
        "doctor_appointments",
        sa.Column("id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column(
            "doctor_profile_id",
            postgresql.UUID(as_uuid=True),
            nullable=False,
        ),
        sa.Column("patient_id", postgresql.UUID(as_uuid=True), nullable=True),
        sa.Column("patient_name", sa.String(length=255), nullable=False),
        sa.Column("patient_email", sa.String(length=255), nullable=True),
        sa.Column("patient_age_gender", sa.String(length=80), nullable=True),
        sa.Column("chief_complaint", sa.Text(), nullable=False),
        sa.Column("appointment_date", sa.String(length=20), nullable=False),
        sa.Column("time_slot", sa.String(length=40), nullable=False),
        sa.Column(
            "consultation_type",
            sa.String(length=30),
            nullable=False,
            server_default="in_person",
        ),
        sa.Column(
            "status",
            sa.String(length=30),
            nullable=False,
            server_default="pending",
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
        sa.ForeignKeyConstraint(
            ["doctor_profile_id"],
            ["doctor_profiles.id"],
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["patient_id"],
            ["users.id"],
            ondelete="SET NULL",
        ),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index(
        op.f("ix_doctor_appointments_doctor_profile_id"),
        "doctor_appointments",
        ["doctor_profile_id"],
        unique=False,
    )
    op.create_index(
        op.f("ix_doctor_appointments_patient_id"),
        "doctor_appointments",
        ["patient_id"],
        unique=False,
    )


def downgrade() -> None:
    op.drop_index(
        op.f("ix_doctor_appointments_patient_id"),
        table_name="doctor_appointments",
    )
    op.drop_index(
        op.f("ix_doctor_appointments_doctor_profile_id"),
        table_name="doctor_appointments",
    )
    op.drop_table("doctor_appointments")
    op.drop_column("prescriptions", "diagnosis")
    op.drop_column("doctor_profiles", "experience_years")
