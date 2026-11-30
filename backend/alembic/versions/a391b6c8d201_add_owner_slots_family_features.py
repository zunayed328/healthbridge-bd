"""Add persistent pharmacy owner, doctor slot, and family features."""

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql
import uuid

revision = "a391b6c8d201"
down_revision = "d14a68b95f30"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        "doctor_slots",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column(
            "doctor_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("demo_doctors.id"),
            nullable=False,
        ),
        sa.Column("day", sa.String(10), nullable=False),
        sa.Column("time", sa.String(20), nullable=False),
        sa.Column("is_booked", sa.Boolean(), server_default=sa.text("false"), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False),
        sa.UniqueConstraint("doctor_id", "day", "time", name="uq_doctor_slot_day_time"),
    )
    connection = op.get_bind()
    existing_bookings = connection.execute(
        sa.text(
            """
            SELECT DISTINCT doctor_id, date, time
            FROM design_appointments
            WHERE status != 'cancelled'
            """
        )
    ).mappings()
    for booking in existing_bookings:
        connection.execute(
            sa.text(
                """
                INSERT INTO doctor_slots (id, doctor_id, day, time, is_booked)
                VALUES (:id, :doctor_id, :day, :time, true)
                ON CONFLICT (doctor_id, day, time) DO NOTHING
                """
            ),
            {
                "id": uuid.uuid4(),
                "doctor_id": booking["doctor_id"],
                "day": booking["date"],
                "time": booking["time"],
            },
        )
    op.create_table(
        "family_members",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column("user_id", postgresql.UUID(as_uuid=True), sa.ForeignKey("users.id"), nullable=False),
        sa.Column("name", sa.String(255), nullable=False),
        sa.Column("relationship", sa.String(80), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False),
    )
    op.create_index("ix_family_members_user_id", "family_members", ["user_id"])
    op.create_table(
        "pharmacy_daily_metrics",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column("pharmacy_id", postgresql.UUID(as_uuid=True), sa.ForeignKey("pharmacies.id", ondelete="CASCADE"), nullable=False),
        sa.Column("day", sa.Date(), nullable=False),
        sa.Column("views", sa.Integer(), server_default="0", nullable=False),
        sa.Column("searches", sa.Integer(), server_default="0", nullable=False),
        sa.Column("sos", sa.Integer(), server_default="0", nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False),
        sa.UniqueConstraint("pharmacy_id", "day", name="uq_pharmacy_daily_metric"),
    )
    op.create_table(
        "mock_whatsapp_commands",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column("pharmacy_id", postgresql.UUID(as_uuid=True), sa.ForeignKey("pharmacies.id", ondelete="CASCADE"), nullable=False),
        sa.Column("command", sa.String(200), nullable=False),
        sa.Column("reply", sa.Text(), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False),
    )


def downgrade() -> None:
    op.drop_table("mock_whatsapp_commands")
    op.drop_table("pharmacy_daily_metrics")
    op.drop_index("ix_family_members_user_id", table_name="family_members")
    op.drop_table("family_members")
    op.drop_table("doctor_slots")
