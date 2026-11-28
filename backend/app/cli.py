"""Create or promote an admin account.

    python -m app.cli create-admin admin@example.com "Admin Name" <password>
"""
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


if __name__ == "__main__":
    if len(sys.argv) != 5 or sys.argv[1] != "create-admin":
        sys.exit(__doc__)
    create_admin(*sys.argv[2:])
