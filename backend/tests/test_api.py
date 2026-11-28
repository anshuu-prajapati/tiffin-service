"""End-to-end API tests. Uses TEST_DATABASE_URL (Postgres) when set, otherwise in-memory SQLite."""
import os
from datetime import date, timedelta

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.core.db import Base, get_db
from app.core.security import hash_password
from app.main import app
from app.models import User

url = os.getenv("TEST_DATABASE_URL", "sqlite://")
kwargs = {"connect_args": {"check_same_thread": False}, "poolclass": StaticPool} if url.startswith("sqlite") else {}
engine = create_engine(url, **kwargs)
TestSession = sessionmaker(bind=engine, autoflush=False, expire_on_commit=False)


@pytest.fixture(autouse=True)
def db():
    Base.metadata.drop_all(engine)
    Base.metadata.create_all(engine)

    def override():
        s = TestSession()
        try:
            yield s
        finally:
            s.close()

    app.dependency_overrides[get_db] = override
    yield
    app.dependency_overrides.clear()


client = TestClient(app)
TODAY = date.today()


def auth(token: str) -> dict:
    return {"Authorization": f"Bearer {token}"}


@pytest.fixture
def admin() -> dict:
    with TestSession() as s:
        s.add(User(email="admin@test.io", full_name="Admin", password_hash=hash_password("adminpass1"), role="admin"))
        s.commit()
    r = client.post("/auth/login", json={"email": "admin@test.io", "password": "adminpass1"})
    return auth(r.json()["access_token"])


@pytest.fixture
def customer() -> dict:
    r = client.post(
        "/auth/register", json={"email": "c@test.io", "full_name": "Cust", "password": "custpass1"}
    )
    assert r.status_code == 201, r.text
    return auth(r.json()["access_token"])


@pytest.fixture
def plan(admin) -> dict:
    r = client.post(
        "/tiffin/plans",
        headers=admin,
        json={"name": "Daily Veg", "meal_type": "veg", "meals_per_day": 2, "price_per_day": "120.00", "duration_days": 30},
    )
    assert r.status_code == 201, r.text
    return r.json()


def test_auth_required():
    assert client.get("/tiffin/plans").status_code == 401
    assert client.get("/tiffin/plans", headers=auth("garbage")).status_code == 401


def test_plan_crud_and_permissions(admin, customer, plan):
    assert plan["total_price"] == "3600.00"
    # customer cannot create
    assert client.post("/tiffin/plans", headers=customer, json={}).status_code in (403, 422)
    r = client.patch(f"/tiffin/plans/{plan['id']}", headers=admin, json={"price_per_day": "100"})
    assert r.json()["price_per_day"] == "100.00"
    assert len(client.get("/tiffin/plans", headers=customer).json()) == 1
    client.patch(f"/tiffin/plans/{plan['id']}/deactivate", headers=admin)
    assert client.get("/tiffin/plans", headers=customer).json() == []
    assert client.get(f"/tiffin/plans/{plan['id']}", headers=customer).status_code == 404
    assert len(client.get("/tiffin/plans?include_inactive=true", headers=admin).json()) == 1


def test_menu_crud(admin, customer, plan):
    body = {"plan_id": plan["id"], "day_of_week": 0, "meal_slot": "lunch", "name": "Dal Rice"}
    r = client.post("/tiffin/menu", headers=admin, json=body)
    assert r.status_code == 201
    mid = r.json()["id"]
    assert client.post("/tiffin/menu", headers=customer, json=body).status_code == 403
    r = client.patch(f"/tiffin/menu/{mid}", headers=admin, json={"name": "Rajma Rice"})
    assert r.json()["name"] == "Rajma Rice"
    menu = client.get(f"/tiffin/plans/{plan['id']}/menu", headers=customer).json()
    assert [m["name"] for m in menu] == ["Rajma Rice"]
    assert client.delete(f"/tiffin/menu/{mid}", headers=admin).status_code == 204
    assert client.get(f"/tiffin/plans/{plan['id']}/menu", headers=customer).json() == []


def test_subscription_lifecycle(admin, customer, plan):
    r = client.post(
        "/subscriptions/",
        headers=customer,
        json={"plan_id": plan["id"], "start_date": str(TODAY), "delivery_address": "12 Baker Street"},
    )
    assert r.status_code == 201, r.text
    sub = r.json()
    sid = sub["id"]
    assert sub["status"] == "pending"
    assert sub["end_date"] == str(TODAY + timedelta(days=29))
    assert sub["total_amount"] == "3600.00"

    # cannot pause a pending sub
    assert client.patch(f"/subscriptions/{sid}/pause", headers=customer).status_code == 409
    # deliveries require active
    assert client.post(f"/subscriptions/{sid}/deliveries", headers=customer,
                       json={"delivery_date": str(TODAY), "meal_slot": "lunch"}).status_code == 409

    assert client.patch(f"/subscriptions/{sid}/confirm", headers=customer).json()["status"] == "active"

    r = client.post(f"/subscriptions/{sid}/deliveries", headers=customer,
                    json={"delivery_date": str(TODAY), "until_date": str(TODAY + timedelta(days=2)), "meal_slot": "lunch"})
    assert r.status_code == 201 and len(r.json()) == 3
    # duplicate
    assert client.post(f"/subscriptions/{sid}/deliveries", headers=customer,
                       json={"delivery_date": str(TODAY), "meal_slot": "lunch"}).status_code == 409
    # out of range
    assert client.post(f"/subscriptions/{sid}/deliveries", headers=customer,
                       json={"delivery_date": str(TODAY + timedelta(days=40)), "meal_slot": "lunch"}).status_code == 422

    did = r.json()[0]["id"]
    assert client.patch(f"/subscriptions/{sid}/deliveries/{did}", headers=customer, json={"status": "delivered"}).status_code == 403
    r = client.patch(f"/subscriptions/{sid}/deliveries/{did}", headers=admin, json={"status": "delivered"})
    assert r.json()["status"] == "delivered" and r.json()["delivered_at"]

    r = client.patch(f"/subscriptions/{sid}/pause", headers=customer)
    assert r.json()["status"] == "paused" and r.json()["paused_on"] == str(TODAY)
    statuses = [d["status"] for d in client.get(f"/subscriptions/{sid}/deliveries", headers=customer).json()]
    assert statuses == ["delivered", "skipped", "skipped"]

    r = client.patch(f"/subscriptions/{sid}/resume", headers=customer)
    assert r.json()["status"] == "active"

    # re-scheduling a skipped delivery revives it
    r = client.post(f"/subscriptions/{sid}/deliveries", headers=customer,
                    json={"delivery_date": str(TODAY + timedelta(days=1)), "meal_slot": "lunch"})
    assert r.status_code == 201 and r.json()[0]["status"] == "scheduled"

    r = client.post(f"/subscriptions/{sid}/renew", headers=customer)
    assert r.status_code == 201
    renewed = r.json()
    assert renewed["renewed_from_id"] == sid
    assert renewed["start_date"] == str(TODAY + timedelta(days=30))

    r = client.patch(f"/subscriptions/{sid}/cancel", headers=customer, json={"reason": "Moving"})
    assert r.json()["status"] == "cancelled" and r.json()["cancel_reason"] == "Moving"
    assert client.patch(f"/subscriptions/{sid}/resume", headers=customer).status_code == 409


def test_subscription_visibility(admin, customer, plan):
    client.post("/subscriptions/", headers=customer,
                json={"plan_id": plan["id"], "start_date": str(TODAY), "delivery_address": "12 Baker Street"})
    other = client.post("/auth/register", json={"email": "o@test.io", "full_name": "Other", "password": "otherpass1"})
    other_h = auth(other.json()["access_token"])
    assert client.get("/subscriptions/", headers=other_h).json() == []
    assert client.get("/subscriptions/1", headers=other_h).status_code == 404
    assert len(client.get("/subscriptions/", headers=admin).json()) == 1


def test_validation(customer, plan):
    r = client.post("/subscriptions/", headers=customer,
                    json={"plan_id": plan["id"], "start_date": str(TODAY - timedelta(days=1)), "delivery_address": "12 Baker Street"})
    assert r.status_code == 422
    r = client.post("/auth/register", json={"email": "bad", "full_name": "X", "password": "short"})
    assert r.status_code == 422
