import argparse
import getpass
import sys

from sqlalchemy import func, select

from app.core.config import settings
from app.core.security import hash_password
from app.database.connection import SessionLocal
from app.models.enums import Role
from app.models.user import User


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Create the first administrator account")
    parser.add_argument("--email", default=settings.ADMIN_EMAIL)
    parser.add_argument("--password", default=settings.ADMIN_PASSWORD)
    parser.add_argument("--full-name", default=settings.ADMIN_FULL_NAME)
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    email = args.email
    if not email:
        email = input("Admin email: ").strip()
    if not email:
        print("An email address is required.", file=sys.stderr)
        return 2

    password = args.password
    if not password:
        password = getpass.getpass("Admin password: ")
        confirmation = getpass.getpass("Confirm password: ")
        if password != confirmation:
            print("Passwords do not match.", file=sys.stderr)
            return 2
    if len(password) < 8:
        print("Password must be at least 8 characters.", file=sys.stderr)
        return 2

    email = email.lower()
    db = SessionLocal()
    try:
        existing = db.execute(
            select(User).where(func.lower(User.email) == email)
        ).scalar_one_or_none()
        if existing is not None:
            print("An account with this email already exists.", file=sys.stderr)
            return 1
        full_name = (args.full_name or "System Administrator").strip()
        first_name, _, last_name = full_name.partition(" ")
        user = User(
            email=email,
            hashed_password=hash_password(password),
            first_name=first_name or "System",
            last_name=last_name or "Administrator",
            role=Role.ADMIN,
            is_active=True,
        )
        db.add(user)
        db.commit()
        print(f"Administrator created: {email}")
        return 0
    finally:
        db.close()


if __name__ == "__main__":
    raise SystemExit(main())
