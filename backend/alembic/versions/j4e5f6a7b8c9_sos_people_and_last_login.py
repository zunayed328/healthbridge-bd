"""Keep who asked for help, who answered, and when a user last signed in."""

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql


revision = "j4e5f6a7b8c9"
down_revision = "i3d4e5f6a7b8"
branch_labels = None
depends_on = None

_COLUMNS = (
    ("requester_name", sa.String(255)),
    ("requester_phone", sa.String(30)),
    ("responder_id", postgresql.UUID(as_uuid=True)),
    ("responder_name", sa.String(255)),
    ("responder_phone", sa.String(30)),
    ("responder_role", sa.String(30)),
    ("responded_at", sa.DateTime(timezone=True)),
    ("resolved_at", sa.DateTime(timezone=True)),
)


def upgrade() -> None:
    for name, kind in _COLUMNS:
        op.add_column("sos_alerts", sa.Column(name, kind, nullable=True))
    op.create_foreign_key(
        "fk_sos_alerts_responder_id",
        "sos_alerts",
        "users",
        ["responder_id"],
        ["id"],
        ondelete="SET NULL",
    )
    op.create_index("ix_sos_alerts_created_at", "sos_alerts", ["created_at"])
    op.add_column(
        "users",
        sa.Column("last_login_at", sa.DateTime(timezone=True), nullable=True),
    )


def downgrade() -> None:
    op.drop_column("users", "last_login_at")
    op.drop_index("ix_sos_alerts_created_at", table_name="sos_alerts")
    op.drop_constraint(
        "fk_sos_alerts_responder_id", "sos_alerts", type_="foreignkey"
    )
    for name, _ in reversed(_COLUMNS):
        op.drop_column("sos_alerts", name)
