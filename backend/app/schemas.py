from datetime import date, datetime
from decimal import Decimal
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, computed_field, model_validator

MealType = Literal["veg", "non_veg", "jain", "mixed"]
MealSlot = Literal["breakfast", "lunch", "dinner"]
SubStatus = Literal["pending", "active", "paused", "cancelled", "expired"]
DeliveryStatus = Literal["scheduled", "out_for_delivery", "delivered", "missed", "skipped", "cancelled"]

EMAIL_PATTERN = r"^[^@\s]+@[^@\s]+\.[^@\s]+$"


class ORM(BaseModel):
    model_config = ConfigDict(from_attributes=True)


# ---------- Auth ----------
class RegisterIn(BaseModel):
    email: str = Field(pattern=EMAIL_PATTERN, max_length=255)
    full_name: str = Field(min_length=2, max_length=120)
    phone: str | None = Field(default=None, max_length=20)
    password: str = Field(min_length=8, max_length=128)


class LoginIn(BaseModel):
    email: str
    password: str


class UserOut(ORM):
    id: int
    email: str
    full_name: str
    phone: str | None
    role: str


class TokenOut(BaseModel):
    access_token: str
    token_type: str = "bearer"
    user: UserOut


# ---------- Plans ----------
class PlanBase(BaseModel):
    name: str = Field(min_length=2, max_length=120)
    description: str | None = Field(default=None, max_length=2000)
    meal_type: MealType
    meals_per_day: int = Field(ge=1, le=3)
    price_per_day: Decimal = Field(gt=0, max_digits=10, decimal_places=2)
    duration_days: int = Field(ge=1, le=365)


class PlanCreate(PlanBase):
    pass


class PlanUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=2, max_length=120)
    description: str | None = Field(default=None, max_length=2000)
    meal_type: MealType | None = None
    meals_per_day: int | None = Field(default=None, ge=1, le=3)
    price_per_day: Decimal | None = Field(default=None, gt=0, max_digits=10, decimal_places=2)
    duration_days: int | None = Field(default=None, ge=1, le=365)
    is_active: bool | None = None


class PlanOut(ORM, PlanBase):
    id: int
    is_active: bool
    created_at: datetime
    updated_at: datetime

    @computed_field
    @property
    def total_price(self) -> Decimal:
        return self.price_per_day * self.duration_days


# ---------- Menu ----------
class MenuItemBase(BaseModel):
    day_of_week: int = Field(ge=0, le=6, description="0 = Monday … 6 = Sunday")
    meal_slot: MealSlot
    name: str = Field(min_length=2, max_length=120)
    description: str | None = Field(default=None, max_length=1000)
    is_veg: bool = True


class MenuItemCreate(MenuItemBase):
    plan_id: int


class MenuItemUpdate(BaseModel):
    day_of_week: int | None = Field(default=None, ge=0, le=6)
    meal_slot: MealSlot | None = None
    name: str | None = Field(default=None, min_length=2, max_length=120)
    description: str | None = Field(default=None, max_length=1000)
    is_veg: bool | None = None


class MenuItemOut(ORM, MenuItemBase):
    id: int
    plan_id: int
    created_at: datetime
    updated_at: datetime


# ---------- Subscriptions ----------
class SubscriptionCreate(BaseModel):
    plan_id: int
    start_date: date
    delivery_address: str = Field(min_length=5, max_length=500)
    delivery_instructions: str | None = Field(default=None, max_length=500)


class CancelIn(BaseModel):
    reason: str | None = Field(default=None, max_length=500)


class PlanBrief(ORM):
    id: int
    name: str
    meal_type: str
    meals_per_day: int
    price_per_day: Decimal
    duration_days: int


class UserBrief(ORM):
    id: int
    full_name: str
    email: str


class SubscriptionOut(ORM):
    id: int
    user_id: int
    plan_id: int
    status: SubStatus
    start_date: date
    end_date: date
    delivery_address: str
    delivery_instructions: str | None
    total_amount: Decimal
    paused_on: date | None
    cancel_reason: str | None
    renewed_from_id: int | None
    created_at: datetime
    updated_at: datetime
    plan: PlanBrief
    user: UserBrief


# ---------- Deliveries ----------
class DeliveryCreate(BaseModel):
    delivery_date: date
    until_date: date | None = Field(default=None, description="Schedule every day up to this date (inclusive)")
    meal_slot: MealSlot
    notes: str | None = Field(default=None, max_length=500)

    @model_validator(mode="after")
    def _range(self):
        if self.until_date and self.until_date < self.delivery_date:
            raise ValueError("until_date must be on or after delivery_date")
        return self


class DeliveryUpdate(BaseModel):
    status: DeliveryStatus | None = None
    notes: str | None = Field(default=None, max_length=500)


class DeliveryOut(ORM):
    id: int
    subscription_id: int
    delivery_date: date
    meal_slot: MealSlot
    status: DeliveryStatus
    notes: str | None
    delivered_at: datetime | None
    created_at: datetime
    updated_at: datetime
