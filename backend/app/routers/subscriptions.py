from datetime import date, datetime, timedelta, timezone

from fastapi import APIRouter, HTTPException, Query, status
from sqlalchemy import select, update

from app.core.deps import DB, AdminUser, CurrentUser
from app.models import SubscriptionDelivery, TiffinPlan, TiffinSubscription, User
from app.schemas import (
    CancelIn,
    DeliveryCreate,
    DeliveryOut,
    DeliveryUpdate,
    SubscriptionCreate,
    SubscriptionOut,
    SubStatus,
)

router = APIRouter(prefix="/subscriptions", tags=["subscriptions"])


# ---------- helpers ----------
def _expire_finished(db: DB, subs: list[TiffinSubscription]) -> None:
    """Active subscriptions whose end date has passed become expired."""
    today = date.today()
    changed = False
    for sub in subs:
        if sub.status == "active" and sub.end_date < today:
            sub.status = "expired"
            changed = True
    if changed:
        db.commit()


def _get_sub(db: DB, sub_id: int, user: User) -> TiffinSubscription:
    sub = db.get(TiffinSubscription, sub_id)
    if not sub or (user.role != "admin" and sub.user_id != user.id):
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Subscription not found")
    _expire_finished(db, [sub])
    return sub


def _require_status(sub: TiffinSubscription, *allowed: str, action: str) -> None:
    if sub.status not in allowed:
        raise HTTPException(
            status.HTTP_409_CONFLICT,
            f"Cannot {action} a subscription that is {sub.status}",
        )


def _skip_upcoming(db: DB, sub_id: int, from_date: date, new_status: str) -> None:
    db.execute(
        update(SubscriptionDelivery)
        .where(
            SubscriptionDelivery.subscription_id == sub_id,
            SubscriptionDelivery.delivery_date >= from_date,
            SubscriptionDelivery.status == "scheduled",
        )
        .values(status=new_status)
    )


def _build(plan: TiffinPlan, user_id: int, start: date, **extra) -> TiffinSubscription:
    return TiffinSubscription(
        user_id=user_id,
        plan_id=plan.id,
        status="pending",
        start_date=start,
        end_date=start + timedelta(days=plan.duration_days - 1),
        total_amount=plan.price_per_day * plan.duration_days,
        **extra,
    )


# ---------- subscriptions ----------
@router.get("/", response_model=list[SubscriptionOut])
def list_subscriptions(
    db: DB,
    user: CurrentUser,
    status_: SubStatus | None = Query(None, alias="status"),
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=200),
):
    q = select(TiffinSubscription).order_by(TiffinSubscription.created_at.desc())
    if user.role != "admin":
        q = q.where(TiffinSubscription.user_id == user.id)
    if status_:
        q = q.where(TiffinSubscription.status == status_)
    subs = list(db.scalars(q.offset(skip).limit(limit)).unique().all())
    _expire_finished(db, subs)
    return subs


@router.post("/", response_model=SubscriptionOut, status_code=status.HTTP_201_CREATED)
def create_subscription(body: SubscriptionCreate, db: DB, user: CurrentUser):
    if body.start_date < date.today():
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, "Start date cannot be in the past")
    plan = db.get(TiffinPlan, body.plan_id)
    if not plan or not plan.is_active:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Plan not found or inactive")
    sub = _build(
        plan,
        user.id,
        body.start_date,
        delivery_address=body.delivery_address.strip(),
        delivery_instructions=body.delivery_instructions,
    )
    db.add(sub)
    db.commit()
    db.refresh(sub)
    return sub


@router.get("/{subscription_id}", response_model=SubscriptionOut)
def get_subscription(subscription_id: int, db: DB, user: CurrentUser):
    return _get_sub(db, subscription_id, user)


@router.patch("/{subscription_id}/confirm", response_model=SubscriptionOut)
def confirm_subscription(subscription_id: int, db: DB, user: CurrentUser):
    sub = _get_sub(db, subscription_id, user)
    _require_status(sub, "pending", action="confirm")
    if sub.end_date < date.today():
        raise HTTPException(status.HTTP_409_CONFLICT, "Subscription period has already ended")
    sub.status = "active"
    db.commit()
    db.refresh(sub)
    return sub


@router.patch("/{subscription_id}/cancel", response_model=SubscriptionOut)
def cancel_subscription(subscription_id: int, db: DB, user: CurrentUser, body: CancelIn | None = None):
    sub = _get_sub(db, subscription_id, user)
    _require_status(sub, "pending", "active", "paused", action="cancel")
    sub.status = "cancelled"
    sub.paused_on = None
    sub.cancel_reason = body.reason if body else None
    _skip_upcoming(db, sub.id, date.today(), "cancelled")
    db.commit()
    db.refresh(sub)
    return sub


@router.patch("/{subscription_id}/pause", response_model=SubscriptionOut)
def pause_subscription(subscription_id: int, db: DB, user: CurrentUser):
    sub = _get_sub(db, subscription_id, user)
    _require_status(sub, "active", action="pause")
    today = date.today()
    sub.status = "paused"
    sub.paused_on = today
    _skip_upcoming(db, sub.id, today, "skipped")
    db.commit()
    db.refresh(sub)
    return sub


@router.patch("/{subscription_id}/resume", response_model=SubscriptionOut)
def resume_subscription(subscription_id: int, db: DB, user: CurrentUser):
    sub = _get_sub(db, subscription_id, user)
    _require_status(sub, "paused", action="resume")
    # Extend the end date by the number of paused days that fell inside the plan period.
    paused_from = max(sub.paused_on or date.today(), sub.start_date)
    paused_days = max(0, (date.today() - paused_from).days)
    sub.end_date += timedelta(days=paused_days)
    sub.status = "active"
    sub.paused_on = None
    db.commit()
    db.refresh(sub)
    return sub


@router.post("/{subscription_id}/renew", response_model=SubscriptionOut, status_code=status.HTTP_201_CREATED)
def renew_subscription(subscription_id: int, db: DB, user: CurrentUser):
    old = _get_sub(db, subscription_id, user)
    _require_status(old, "active", "expired", "cancelled", action="renew")
    plan = db.get(TiffinPlan, old.plan_id)
    if not plan.is_active:
        raise HTTPException(status.HTTP_409_CONFLICT, "This plan is no longer offered")
    start = max(date.today(), old.end_date + timedelta(days=1)) if old.status == "active" else date.today()
    new = _build(
        plan,
        old.user_id,
        start,
        delivery_address=old.delivery_address,
        delivery_instructions=old.delivery_instructions,
        renewed_from_id=old.id,
    )
    db.add(new)
    db.commit()
    db.refresh(new)
    return new


# ---------- deliveries ----------
@router.get("/{subscription_id}/deliveries", response_model=list[DeliveryOut])
def list_deliveries(subscription_id: int, db: DB, user: CurrentUser):
    _get_sub(db, subscription_id, user)
    q = (
        select(SubscriptionDelivery)
        .where(SubscriptionDelivery.subscription_id == subscription_id)
        .order_by(SubscriptionDelivery.delivery_date, SubscriptionDelivery.meal_slot)
    )
    return db.scalars(q).all()


@router.post(
    "/{subscription_id}/deliveries",
    response_model=list[DeliveryOut],
    status_code=status.HTTP_201_CREATED,
)
def schedule_deliveries(subscription_id: int, body: DeliveryCreate, db: DB, user: CurrentUser):
    sub = _get_sub(db, subscription_id, user)
    _require_status(sub, "active", action="schedule deliveries for")
    last = body.until_date or body.delivery_date
    if body.delivery_date < max(sub.start_date, date.today()) or last > sub.end_date:
        raise HTTPException(
            status.HTTP_422_UNPROCESSABLE_ENTITY,
            f"Deliveries must fall between {max(sub.start_date, date.today())} and {sub.end_date}",
        )

    existing = {
        d.delivery_date: d
        for d in db.scalars(
            select(SubscriptionDelivery).where(
                SubscriptionDelivery.subscription_id == sub.id,
                SubscriptionDelivery.meal_slot == body.meal_slot,
                SubscriptionDelivery.delivery_date.between(body.delivery_date, last),
            )
        )
    }
    touched: list[SubscriptionDelivery] = []
    day = body.delivery_date
    while day <= last:
        d = existing.get(day)
        if d is None:
            d = SubscriptionDelivery(
                subscription_id=sub.id, delivery_date=day, meal_slot=body.meal_slot, notes=body.notes
            )
            db.add(d)
            touched.append(d)
        elif d.status in ("skipped", "cancelled"):
            d.status, d.notes = "scheduled", body.notes or d.notes
            touched.append(d)
        day += timedelta(days=1)

    if not touched:
        raise HTTPException(status.HTTP_409_CONFLICT, "Those deliveries are already scheduled")
    db.commit()
    for d in touched:
        db.refresh(d)
    return touched


@router.patch("/{subscription_id}/deliveries/{delivery_id}", response_model=DeliveryOut)
def update_delivery(subscription_id: int, delivery_id: int, body: DeliveryUpdate, db: DB, _: AdminUser):
    d = db.get(SubscriptionDelivery, delivery_id)
    if not d or d.subscription_id != subscription_id:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Delivery not found")
    if body.status:
        d.status = body.status
        d.delivered_at = datetime.now(timezone.utc) if body.status == "delivered" else None
    if body.notes is not None:
        d.notes = body.notes
    db.commit()
    db.refresh(d)
    return d
