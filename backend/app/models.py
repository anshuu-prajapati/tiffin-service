from datetime import date, datetime
from decimal import Decimal

from sqlalchemy import (
    Boolean,
    CheckConstraint,
    Date,
    DateTime,
    ForeignKey,
    Index,
    Integer,
    Numeric,
    SmallInteger,
    String,
    Text,
    UniqueConstraint,
    func,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.core.db import Base

MEAL_TYPES = ("veg", "non_veg", "jain", "mixed")
MEAL_SLOTS = ("breakfast", "lunch", "dinner")
SUB_STATUSES = ("pending", "active", "paused", "cancelled", "expired")
DELIVERY_STATUSES = ("scheduled", "out_for_delivery", "delivered", "missed", "skipped", "cancelled")


def _in(column: str, values: tuple[str, ...]) -> str:
    return f"{column} IN ({', '.join(repr(v) for v in values)})"


class TimestampMixin:
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), onupdate=func.now()
    )


class User(TimestampMixin, Base):
    __tablename__ = "users"
    __table_args__ = (CheckConstraint("role IN ('admin', 'customer')", name="ck_users_role"),)

    id: Mapped[int] = mapped_column(primary_key=True)
    email: Mapped[str] = mapped_column(String(255), unique=True, index=True)
    full_name: Mapped[str] = mapped_column(String(120))
    phone: Mapped[str | None] = mapped_column(String(20))
    password_hash: Mapped[str] = mapped_column(String(255))
    role: Mapped[str] = mapped_column(String(20), default="customer", server_default="customer")


class TiffinPlan(TimestampMixin, Base):
    __tablename__ = "tiffin_plans"
    __table_args__ = (
        CheckConstraint(_in("meal_type", MEAL_TYPES), name="ck_tiffin_plans_meal_type"),
        CheckConstraint("meals_per_day BETWEEN 1 AND 3", name="ck_tiffin_plans_meals_per_day"),
        CheckConstraint("price_per_day > 0", name="ck_tiffin_plans_price"),
        CheckConstraint("duration_days > 0", name="ck_tiffin_plans_duration"),
        Index("ix_tiffin_plans_is_active", "is_active"),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    name: Mapped[str] = mapped_column(String(120))
    description: Mapped[str | None] = mapped_column(Text)
    meal_type: Mapped[str] = mapped_column(String(20))
    meals_per_day: Mapped[int] = mapped_column(SmallInteger)
    price_per_day: Mapped[Decimal] = mapped_column(Numeric(10, 2))
    duration_days: Mapped[int] = mapped_column(Integer)
    is_active: Mapped[bool] = mapped_column(Boolean, default=True, server_default="true")
    created_by: Mapped[int | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))

    menu_items: Mapped[list["TiffinMenuItem"]] = relationship(
        back_populates="plan", cascade="all, delete-orphan", passive_deletes=True
    )


class TiffinMenuItem(TimestampMixin, Base):
    __tablename__ = "tiffin_menu_items"
    __table_args__ = (
        CheckConstraint("day_of_week BETWEEN 0 AND 6", name="ck_tiffin_menu_items_day"),
        CheckConstraint(_in("meal_slot", MEAL_SLOTS), name="ck_tiffin_menu_items_slot"),
        Index("ix_tiffin_menu_items_plan_day", "plan_id", "day_of_week"),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    plan_id: Mapped[int] = mapped_column(ForeignKey("tiffin_plans.id", ondelete="CASCADE"))
    day_of_week: Mapped[int] = mapped_column(SmallInteger)  # 0 = Monday
    meal_slot: Mapped[str] = mapped_column(String(20))
    name: Mapped[str] = mapped_column(String(120))
    description: Mapped[str | None] = mapped_column(Text)
    is_veg: Mapped[bool] = mapped_column(Boolean, default=True, server_default="true")

    plan: Mapped[TiffinPlan] = relationship(back_populates="menu_items")


class TiffinSubscription(TimestampMixin, Base):
    __tablename__ = "tiffin_subscriptions"
    __table_args__ = (
        CheckConstraint(_in("status", SUB_STATUSES), name="ck_tiffin_subscriptions_status"),
        CheckConstraint("end_date >= start_date", name="ck_tiffin_subscriptions_dates"),
        Index("ix_tiffin_subscriptions_user_status", "user_id", "status"),
        Index("ix_tiffin_subscriptions_plan", "plan_id"),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"))
    plan_id: Mapped[int] = mapped_column(ForeignKey("tiffin_plans.id", ondelete="RESTRICT"))
    status: Mapped[str] = mapped_column(String(20), default="pending", server_default="pending")
    start_date: Mapped[date] = mapped_column(Date)
    end_date: Mapped[date] = mapped_column(Date)
    delivery_address: Mapped[str] = mapped_column(Text)
    delivery_instructions: Mapped[str | None] = mapped_column(Text)
    total_amount: Mapped[Decimal] = mapped_column(Numeric(10, 2))
    paused_on: Mapped[date | None] = mapped_column(Date)
    cancel_reason: Mapped[str | None] = mapped_column(Text)
    renewed_from_id: Mapped[int | None] = mapped_column(
        ForeignKey("tiffin_subscriptions.id", ondelete="SET NULL")
    )

    plan: Mapped[TiffinPlan] = relationship(lazy="joined")
    user: Mapped[User] = relationship(lazy="joined")
    deliveries: Mapped[list["SubscriptionDelivery"]] = relationship(
        back_populates="subscription", cascade="all, delete-orphan", passive_deletes=True
    )


class SubscriptionDelivery(TimestampMixin, Base):
    __tablename__ = "subscription_deliveries"
    __table_args__ = (
        CheckConstraint(_in("meal_slot", MEAL_SLOTS), name="ck_subscription_deliveries_slot"),
        CheckConstraint(_in("status", DELIVERY_STATUSES), name="ck_subscription_deliveries_status"),
        UniqueConstraint("subscription_id", "delivery_date", "meal_slot", name="uq_delivery_per_slot"),
        Index("ix_subscription_deliveries_date_status", "delivery_date", "status"),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    subscription_id: Mapped[int] = mapped_column(
        ForeignKey("tiffin_subscriptions.id", ondelete="CASCADE"), index=True
    )
    delivery_date: Mapped[date] = mapped_column(Date)
    meal_slot: Mapped[str] = mapped_column(String(20))
    status: Mapped[str] = mapped_column(String(20), default="scheduled", server_default="scheduled")
    notes: Mapped[str | None] = mapped_column(Text)
    delivered_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))

    subscription: Mapped[TiffinSubscription] = relationship(back_populates="deliveries")
