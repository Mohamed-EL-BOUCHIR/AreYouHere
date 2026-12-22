from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session, selectinload

from app.models.enums import Role
from app.models.student import Student
from app.models.user import User


class UserRepository:
    def __init__(self, db: Session):
        self.db = db

    def get_by_id(self, user_id: int) -> User | None:
        return self.db.get(User, user_id)

    def get_by_email(self, email: str) -> User | None:
        stmt = select(User).where(func.lower(User.email) == email.lower())
        return self.db.execute(stmt).scalar_one_or_none()

    def get_with_profile(self, user_id: int) -> User | None:
        stmt = (
            select(User)
            .where(User.id == user_id)
            .options(
                selectinload(User.student).selectinload(Student.academic_group),
                selectinload(User.professor),
            )
        )
        return self.db.execute(stmt).scalar_one_or_none()

    def list_users(
        self,
        *,
        role: Role | None = None,
        search: str | None = None,
        is_active: bool | None = None,
        offset: int = 0,
        limit: int = 20,
    ) -> tuple[list[User], int]:
        filters = []
        if role is not None:
            filters.append(User.role == role)
        if is_active is not None:
            filters.append(User.is_active == is_active)
        if search:
            pattern = f"%{search.strip()}%"
            filters.append(
                or_(
                    User.email.ilike(pattern),
                    User.first_name.ilike(pattern),
                    User.last_name.ilike(pattern),
                )
            )

        count_stmt = select(func.count()).select_from(User).where(*filters)
        total = self.db.execute(count_stmt).scalar_one()
        stmt = (
            select(User)
            .where(*filters)
            .options(
                selectinload(User.student).selectinload(Student.academic_group),
                selectinload(User.professor),
            )
            .order_by(User.id)
            .offset(offset)
            .limit(limit)
        )
        items = list(self.db.execute(stmt).scalars().all())
        return items, total

    def create(self, user: User) -> User:
        self.db.add(user)
        self.db.flush()
        return user

    def delete(self, user: User) -> None:
        self.db.delete(user)
        self.db.flush()
