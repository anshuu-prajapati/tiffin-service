"""Admin account commands.

    python -m app.cli create-admin admin@example.com "Admin Name" <password>
    python -m app.cli bootstrap-admin    # reads ADMIN_EMAIL / ADMIN_PASSWORD / ADMIN_NAME; no-op if unset
"""
import os
import sys

from sqlalchemy import select

from app.core.db import SessionLocal
from app.core.security import hash_password
from app.models import User


def create_admin(email: str, full_name: str, password: str) -> None:
    with SessionLocal() as db:
        user = db.scalar(select(User).where(User.email == email.lower()))
        if user:
            user.role = "admin"
            print(f"Promoted {email} to admin")
        else:
            db.add(User(email=email.lower(), full_name=full_name, password_hash=hash_password(password), role="admin"))
            print(f"Created admin {email}")
        db.commit()


def bootstrap_admin() -> None:
    """Used on hosts without a shell: create the admin from env vars on first boot only."""
    email, password = os.getenv("ADMIN_EMAIL"), os.getenv("ADMIN_PASSWORD")
    if not email or not password:
        print("ADMIN_EMAIL/ADMIN_PASSWORD not set; skipping admin bootstrap")
        return
    with SessionLocal() as db:
        if db.scalar(select(User).where(User.email == email.lower())):
            print("Admin already exists")
            return
    create_admin(email, os.getenv("ADMIN_NAME", "Admin"), password)


if __name__ == "__main__":
    if len(sys.argv) == 5 and sys.argv[1] == "create-admin":
        create_admin(*sys.argv[2:])
    elif len(sys.argv) == 2 and sys.argv[1] == "bootstrap-admin":
        bootstrap_admin()
    else:
        sys.exit(__doc__)
