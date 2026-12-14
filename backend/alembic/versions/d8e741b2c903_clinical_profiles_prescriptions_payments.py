"""Add doctor profiles, e-prescriptions, and payment transactions."""

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

revision = "d8e741b2c903"
down_revision = "c6a9e31f8042"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column(
        "design_appointments",
        sa.Column(
            "payment_status", sa.String(length=20), nullable=False,
            server_default="unpaid",
        ),
    )
    op.add_column(
        "medicine_orders",
        sa.Column(
            "payment_status", sa.String(length=20), nullable=False,
            server_default="unpaid",
        ),
    )
    op.create_table(
        "doctor_profiles",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column(
            "user_id", postgresql.UUID(as_uuid=True),
            sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False,
        ),
        sa.Column("bmdc_registration_number", sa.String(length=100), nullable=False),
        sa.Column("specialty", sa.String(length=150), nullable=False),
        sa.Column("qualifications", sa.Text(), nullable=False),
        sa.Column("chamber_address", sa.Text(), nullable=False),
        sa.Column("consultation_fee", sa.Integer(), nullable=False),
        sa.Column(
            "available_time_slots", postgresql.JSONB(astext_type=sa.Text()),
            nullable=False, server_default="[]",
        ),
        sa.Column(
            "verification_status", sa.String(length=40), nullable=False,
            server_default="pending_admin_review",
        ),
        sa.Column(
            "created_at", sa.DateTime(timezone=True),
            server_default=sa.func.now(), nullable=False,
        ),
        sa.Column(
            "updated_at", sa.DateTime(timezone=True),
            server_default=sa.func.now(), nullable=False,
        ),
        sa.UniqueConstraint("user_id", name="uq_doctor_profiles_user_id"),
        sa.UniqueConstraint(
            "bmdc_registration_number",
            name="uq_doctor_profiles_bmdc_registration_number",
        ),
    )
    op.create_table(
        "prescriptions",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column("prescription_number", sa.String(length=40), nullable=False),
        sa.Column(
            "doctor_profile_id", postgresql.UUID(as_uuid=True),
            sa.ForeignKey("doctor_profiles.id", ondelete="RESTRICT"), nullable=False,
        ),
        sa.Column(
            "patient_id", postgresql.UUID(as_uuid=True),
            sa.ForeignKey("users.id", ondelete="RESTRICT"), nullable=False,
        ),
        sa.Column("advice", sa.Text(), nullable=True),
        sa.Column(
            "created_at", sa.DateTime(timezone=True),
            server_default=sa.func.now(), nullable=False,
        ),
        sa.Column(
            "updated_at", sa.DateTime(timezone=True),
            server_default=sa.func.now(), nullable=False,
        ),
        sa.UniqueConstraint(
            "prescription_number", name="uq_prescriptions_prescription_number"
        ),
    )
    op.create_index(
        "ix_prescriptions_doctor_profile_id", "prescriptions",
        ["doctor_profile_id"],
    )
    op.create_index("ix_prescriptions_patient_id", "prescriptions", ["patient_id"])
    op.create_table(
        "prescription_items",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column(
            "prescription_id", postgresql.UUID(as_uuid=True),
            sa.ForeignKey("prescriptions.id", ondelete="CASCADE"), nullable=False,
        ),
        sa.Column(
            "medicine_id", postgresql.UUID(as_uuid=True),
            sa.ForeignKey("medicine_catalog.id", ondelete="RESTRICT"), nullable=False,
        ),
        sa.Column("dosage_schedule", sa.String(length=30), nullable=False),
        sa.Column("duration_days", sa.Integer(), nullable=False),
        sa.Column("instructions", sa.Text(), nullable=True),
    )
    op.create_index(
        "ix_prescription_items_prescription_id", "prescription_items",
        ["prescription_id"],
    )
    op.create_index(
        "ix_prescription_items_medicine_id", "prescription_items", ["medicine_id"]
    )
    op.create_table(
        "payment_transactions",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column(
            "user_id", postgresql.UUID(as_uuid=True),
            sa.ForeignKey("users.id", ondelete="RESTRICT"), nullable=False,
        ),
        sa.Column("target_type", sa.String(length=20), nullable=False),
        sa.Column("target_id", postgresql.UUID(as_uuid=True), nullable=False),
        sa.Column("amount", sa.Numeric(10, 2), nullable=False),
        sa.Column("currency", sa.String(length=3), nullable=False, server_default="BDT"),
        sa.Column("tran_id", sa.String(length=40), nullable=False),
        sa.Column("val_id", sa.String(length=100), nullable=True),
        sa.Column("gateway_session_key", sa.String(length=255), nullable=True),
        sa.Column("status", sa.String(length=20), nullable=False, server_default="pending"),
        sa.Column("mode", sa.String(length=30), nullable=False),
        sa.Column(
            "created_at", sa.DateTime(timezone=True),
            server_default=sa.func.now(), nullable=False,
        ),
        sa.Column(
            "updated_at", sa.DateTime(timezone=True),
            server_default=sa.func.now(), nullable=False,
        ),
        sa.UniqueConstraint("tran_id", name="uq_payment_transactions_tran_id"),
    )
    op.create_index(
        "ix_payment_transactions_user_id", "payment_transactions", ["user_id"]
    )


def downgrade() -> None:
    op.drop_index("ix_payment_transactions_user_id", table_name="payment_transactions")
    op.drop_table("payment_transactions")
    op.drop_index(
        "ix_prescription_items_medicine_id", table_name="prescription_items"
    )
    op.drop_index(
        "ix_prescription_items_prescription_id", table_name="prescription_items"
    )
    op.drop_table("prescription_items")
    op.drop_index("ix_prescriptions_patient_id", table_name="prescriptions")
    op.drop_index(
        "ix_prescriptions_doctor_profile_id", table_name="prescriptions"
    )
    op.drop_table("prescriptions")
    op.drop_table("doctor_profiles")
    op.drop_column("medicine_orders", "payment_status")
    op.drop_column("design_appointments", "payment_status")
