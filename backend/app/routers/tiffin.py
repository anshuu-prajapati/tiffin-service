from fastapi import APIRouter, HTTPException, Query, Response, status
from sqlalchemy import select

from app.core.deps import DB, AdminUser, CurrentUser
from app.models import TiffinMenuItem, TiffinPlan
from app.schemas import (
    MenuItemCreate,
    MenuItemOut,
    MenuItemUpdate,
    PlanCreate,
    PlanOut,
    PlanUpdate,
)

router = APIRouter(prefix="/tiffin", tags=["tiffin"])


def get_plan_or_404(db: DB, plan_id: int, user=None) -> TiffinPlan:
    plan = db.get(TiffinPlan, plan_id)
    # Customers can't see inactive plans.
    if not plan or (user is not None and user.role != "admin" and not plan.is_active):
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Plan not found")
    return plan


# ---------- Plans ----------
@router.get("/plans", response_model=list[PlanOut])
def list_plans(
    db: DB,
    user: CurrentUser,
    search: str | None = None,
    include_inactive: bool = False,
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=200),
):
    q = select(TiffinPlan).order_by(TiffinPlan.is_active.desc(), TiffinPlan.created_at.desc())
    if not (include_inactive and user.role == "admin"):
        q = q.where(TiffinPlan.is_active.is_(True))
    if search:
        q = q.where(TiffinPlan.name.ilike(f"%{search.strip()}%"))
    return db.scalars(q.offset(skip).limit(limit)).all()


@router.post("/plans", response_model=PlanOut, status_code=status.HTTP_201_CREATED)
def create_plan(body: PlanCreate, db: DB, admin: AdminUser):
    plan = TiffinPlan(**body.model_dump(), created_by=admin.id)
    db.add(plan)
    db.commit()
    db.refresh(plan)
    return plan


@router.get("/plans/{plan_id}", response_model=PlanOut)
def get_plan(plan_id: int, db: DB, user: CurrentUser):
    return get_plan_or_404(db, plan_id, user)


@router.patch("/plans/{plan_id}", response_model=PlanOut)
def update_plan(plan_id: int, body: PlanUpdate, db: DB, _: AdminUser):
    plan = get_plan_or_404(db, plan_id)
    for field, value in body.model_dump(exclude_unset=True).items():
        if value is None and field not in ("description",):
            continue
        setattr(plan, field, value)
    db.commit()
    db.refresh(plan)
    return plan


@router.get("/plans/{plan_id}/menu", response_model=list[MenuItemOut])
def plan_menu(plan_id: int, db: DB, user: CurrentUser):
    get_plan_or_404(db, plan_id, user)
    q = (
        select(TiffinMenuItem)
        .where(TiffinMenuItem.plan_id == plan_id)
        .order_by(TiffinMenuItem.day_of_week, TiffinMenuItem.meal_slot, TiffinMenuItem.id)
    )
    return db.scalars(q).all()


@router.patch("/plans/{plan_id}/deactivate", response_model=PlanOut)
def deactivate_plan(plan_id: int, db: DB, _: AdminUser):
    plan = get_plan_or_404(db, plan_id)
    plan.is_active = False
    db.commit()
    db.refresh(plan)
    return plan


# ---------- Menu ----------
def get_menu_item_or_404(db: DB, menu_id: int) -> TiffinMenuItem:
    item = db.get(TiffinMenuItem, menu_id)
    if not item:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Menu item not found")
    return item


@router.post("/menu", response_model=MenuItemOut, status_code=status.HTTP_201_CREATED)
def create_menu_item(body: MenuItemCreate, db: DB, _: AdminUser):
    get_plan_or_404(db, body.plan_id)
    item = TiffinMenuItem(**body.model_dump())
    db.add(item)
    db.commit()
    db.refresh(item)
    return item


@router.patch("/menu/{menu_id}", response_model=MenuItemOut)
def update_menu_item(menu_id: int, body: MenuItemUpdate, db: DB, _: AdminUser):
    item = get_menu_item_or_404(db, menu_id)
    for field, value in body.model_dump(exclude_unset=True).items():
        if value is None and field != "description":
            continue
        setattr(item, field, value)
    db.commit()
    db.refresh(item)
    return item


@router.delete("/menu/{menu_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_menu_item(menu_id: int, db: DB, _: AdminUser):
    db.delete(get_menu_item_or_404(db, menu_id))
    db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)
