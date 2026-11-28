# Tiffin Service

Plans, weekly menus, subscriptions and delivery tracking.
**Flutter** app · **FastAPI** backend · **PostgreSQL** database · JWT bearer auth.

```
.
├── docker-compose.yml        # PostgreSQL 16
├── backend/                  # FastAPI
│   ├── app/
│   │   ├── core/             # config, db session, JWT/bcrypt, auth deps
│   │   ├── routers/          # auth.py, tiffin.py, subscriptions.py
│   │   ├── models.py         # SQLAlchemy tables
│   │   ├── schemas.py        # Pydantic request/response models
│   │   ├── cli.py            # create-admin command
│   │   └── main.py
│   ├── alembic/versions/     # migrations
│   └── tests/test_api.py
└── app/                      # Flutter
    └── lib/
        ├── core/             # api client, session, theme (Poppins), formatting
        ├── models/           # plan, menu_item, subscription, delivery, user
        ├── services/         # tiffin_service, subscription_service
        ├── widgets/ui.dart   # shared minimal UI kit
        └── screens/          # login, shell, plans/*, subscriptions/*
```

## Run it

**1. Database**

```bash
docker compose up -d            # PG_PORT=5433 docker compose up -d  if 5432 is taken
```

**2. Backend**

```bash
cd backend
python -m venv .venv && .venv/Scripts/activate     # source .venv/bin/activate on macOS/Linux
pip install -r requirements.txt
cp .env.example .env                               # set JWT_SECRET (and the port if you changed it)
alembic upgrade head
python -m app.cli create-admin admin@example.com "Admin" <password>
uvicorn app.main:app --reload
```

API docs: http://localhost:8000/docs

**3. Flutter app**

```bash
cd app
flutter create . --project-name tiffin_app        # first time only: generates android/ios/web folders
flutter pub get
flutter run                                        # add --dart-define=API_URL=http://<host>:8000 for a real device
```

The default API URL is `http://10.0.2.2:8000` on the Android emulator and `http://localhost:8000` everywhere else.

## Roles

| | Customer | Admin |
|---|---|---|
| Browse active plans & menus | ✓ | ✓ (also inactive plans) |
| Create/edit/deactivate plans, manage menu | | ✓ |
| Subscribe, confirm, cancel, pause, resume, renew | own subscriptions | all subscriptions |
| Schedule deliveries | own | all |
| Update delivery status (tracking) | | ✓ |

New sign-ups are customers. Admins are created with `python -m app.cli create-admin`.

## API

All routes except `/auth/register` and `/auth/login` need `Authorization: Bearer <token>`.

| Method | Path | Notes |
|---|---|---|
| POST | `/auth/register`, `/auth/login` | returns `access_token` and `user` |
| GET | `/auth/me` | |
| GET | `/tiffin/plans` | `?search=`, `?include_inactive=true` (admin) |
| POST | `/tiffin/plans` | admin |
| GET / PATCH | `/tiffin/plans/{plan_id}` | PATCH is admin-only |
| GET | `/tiffin/plans/{plan_id}/menu` | |
| PATCH | `/tiffin/plans/{plan_id}/deactivate` | admin |
| POST | `/tiffin/menu` | admin |
| PATCH / DELETE | `/tiffin/menu/{menu_id}` | admin |
| GET / POST | `/subscriptions/` | `?status=` filter |
| GET | `/subscriptions/{id}` | |
| PATCH | `/subscriptions/{id}/confirm` | pending → active |
| PATCH | `/subscriptions/{id}/cancel` | body `{"reason": "..."}` optional; cancels scheduled deliveries |
| PATCH | `/subscriptions/{id}/pause` | active → paused; skips upcoming deliveries |
| PATCH | `/subscriptions/{id}/resume` | paused → active; end date extended by the days paused |
| POST | `/subscriptions/{id}/renew` | creates a new pending subscription that starts after the current one |
| GET | `/subscriptions/{id}/deliveries` | |
| POST | `/subscriptions/{id}/deliveries` | `delivery_date`, optional `until_date` for a range, `meal_slot` |
| PATCH | `/subscriptions/{id}/deliveries/{delivery_id}` | admin; status tracking (extra) |

Status lifecycle: `pending → active ⇄ paused`, any of those → `cancelled`, and `active` → `expired` once the end date passes.

## Database

`users`, `tiffin_plans`, `tiffin_menu_items`, `tiffin_subscriptions`, `subscription_deliveries`.
Foreign keys cascade from plan to its menu items and from subscription to its deliveries. A plan referenced by a subscription can't be deleted (it's deactivated instead). Enum-like columns use CHECK constraints. Indexes cover plan activity, menu by plan and day, subscriptions by user and status, and deliveries by date and status. Each slot can have only one delivery per day (unique constraint).

## Tests

```bash
cd backend
pytest                                              # SQLite in-memory
TEST_DATABASE_URL=postgresql+psycopg://tiffin:tiffin@localhost:5432/tiffin_test pytest   # real Postgres
```
