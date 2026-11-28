"""initial tiffin schema

Revision ID: 0001
Revises:
Create Date: 2026-11-28
"""
import sqlalchemy as sa
from alembic import op

revision = "0001"
down_revision = None
branch_labels = None
depends_on = None


def _timestamps() -> list[sa.Column]:
    return [
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
    ]


def upgrade() -> None:
    op.create_table(
        "users",
        sa.Column("id", sa.Integer, primary_key=True),
        sa.Column("email", sa.String(255), nullable=False),
        sa.Column("full_name", sa.String(120), nullable=False),
        sa.Column("phone", sa.String(20)),
        sa.Column("password_hash", sa.String(255), nullable=False),
        sa.Column("role", sa.String(20), server_default="customer", nullable=False),
        *_timestamps(),
        sa.CheckConstraint("role IN ('admin', 'customer')", name="ck_users_role"),
    )
    op.create_index("ix_users_email", "users", ["email"], unique=True)

    op.create_table(
        "tiffin_plans",
        sa.Column("id", sa.Integer, primary_key=True),
        sa.Column("name", sa.String(120), nullable=False),
        sa.Column("description", sa.Text),
        sa.Column("meal_type", sa.String(20), nullable=False),
        sa.Column("meals_per_day", sa.SmallInteger, nullable=False),
        sa.Column("price_per_day", sa.Numeric(10, 2), nullable=False),
        sa.Column("duration_days", sa.Integer, nullable=False),
        sa.Column("is_active", sa.Boolean, server_default=sa.true(), nullable=False),
        sa.Column("created_by", sa.Integer, sa.ForeignKey("users.id", ondelete="SET NULL")),
        *_timestamps(),
        sa.CheckConstraint("meal_type IN ('veg', 'non_veg', 'jain', 'mixed')", name="ck_tiffin_plans_meal_type"),
        sa.CheckConstraint("meals_per_day BETWEEN 1 AND 3", name="ck_tiffin_plans_meals_per_day"),
        sa.CheckConstraint("price_per_day > 0", name="ck_tiffin_plans_price"),
        sa.CheckConstraint("duration_days > 0", name="ck_tiffin_plans_duration"),
    )
    op.create_index("ix_tiffin_plans_is_active", "tiffin_plans", ["is_active"])

    op.create_table(
        "tiffin_menu_items",
        sa.Column("id", sa.Integer, primary_key=True),
        sa.Column("plan_id", sa.Integer, sa.ForeignKey("tiffin_plans.id", ondelete="CASCADE"), nullable=False),
        sa.Column("day_of_week", sa.SmallInteger, nullable=False),
        sa.Column("meal_slot", sa.String(20), nullable=False),
        sa.Column("name", sa.String(120), nullable=False),
        sa.Column("description", sa.Text),
        sa.Column("is_veg", sa.Boolean, server_default=sa.true(), nullable=False),
        *_timestamps(),
        sa.CheckConstraint("day_of_week BETWEEN 0 AND 6", name="ck_tiffin_menu_items_day"),
        sa.CheckConstraint("meal_slot IN ('breakfast', 'lunch', 'dinner')", name="ck_tiffin_menu_items_slot"),
    )
    op.create_index("ix_tiffin_menu_items_plan_day", "tiffin_menu_items", ["plan_id", "day_of_week"])

    op.create_table(
        "tiffin_subscriptions",
        sa.Column("id", sa.Integer, primary_key=True),
        sa.Column("user_id", sa.Integer, sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
        sa.Column("plan_id", sa.Integer, sa.ForeignKey("tiffin_plans.id", ondelete="RESTRICT"), nullable=False),
        sa.Column("status", sa.String(20), server_default="pending", nullable=False),
        sa.Column("start_date", sa.Date, nullable=False),
        sa.Column("end_date", sa.Date, nullable=False),
        sa.Column("delivery_address", sa.Text, nullable=False),
        sa.Column("delivery_instructions", sa.Text),
        sa.Column("total_amount", sa.Numeric(10, 2), nullable=False),
        sa.Column("paused_on", sa.Date),
        sa.Column("cancel_reason", sa.Text),
        sa.Column(
            "renewed_from_id", sa.Integer, sa.ForeignKey("tiffin_subscriptions.id", ondelete="SET NULL")
        ),
        *_timestamps(),
        sa.CheckConstraint(
            "status IN ('pending', 'active', 'paused', 'cancelled', 'expired')",
            name="ck_tiffin_subscriptions_status",
        ),
        sa.CheckConstraint("end_date >= start_date", name="ck_tiffin_subscriptions_dates"),
    )
    op.create_index("ix_tiffin_subscriptions_user_status", "tiffin_subscriptions", ["user_id", "status"])
    op.create_index("ix_tiffin_subscriptions_plan", "tiffin_subscriptions", ["plan_id"])

    op.create_table(
        "subscription_deliveries",
        sa.Column("id", sa.Integer, primary_key=True),
        sa.Column(
            "subscription_id",
            sa.Integer,
            sa.ForeignKey("tiffin_subscriptions.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("delivery_date", sa.Date, nullable=False),
        sa.Column("meal_slot", sa.String(20), nullable=False),
        sa.Column("status", sa.String(20), server_default="scheduled", nullable=False),
        sa.Column("notes", sa.Text),
        sa.Column("delivered_at", sa.DateTime(timezone=True)),
        *_timestamps(),
        sa.CheckConstraint(
            "meal_slot IN ('breakfast', 'lunch', 'dinner')", name="ck_subscription_deliveries_slot"
        ),
        sa.CheckConstraint(
            "status IN ('scheduled', 'out_for_delivery', 'delivered', 'missed', 'skipped', 'cancelled')",
            name="ck_subscription_deliveries_status",
        ),
        sa.UniqueConstraint("subscription_id", "delivery_date", "meal_slot", name="uq_delivery_per_slot"),
    )
    op.create_index(
        "ix_subscription_deliveries_subscription_id", "subscription_deliveries", ["subscription_id"]
    )
    op.create_index(
        "ix_subscription_deliveries_date_status", "subscription_deliveries", ["delivery_date", "status"]
    )


def downgrade() -> None:
    op.drop_table("subscription_deliveries")
    op.drop_table("tiffin_subscriptions")
    op.drop_table("tiffin_menu_items")
    op.drop_table("tiffin_plans")
    op.drop_table("users")
