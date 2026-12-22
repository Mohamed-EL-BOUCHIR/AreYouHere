from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session, joinedload

from app.models.professor import Professor
from app.models.user import User


class ProfessorRepository:
    def __init__(self, db: Session):
        self.db = db

    def get_by_id(self, professor_id: int) -> Professor | None:
        stmt = (
            select(Professor)
            .where(Professor.id == professor_id)
            .options(joinedload(Professor.user))
        )
        return self.db.execute(stmt).unique().scalar_one_or_none()

    def get_by_user_id(self, user_id: int) -> Professor | None:
        stmt = (
            select(Professor)
            .where(Professor.user_id == user_id)
            .options(joinedload(Professor.user))
        )
        return self.db.execute(stmt).unique().scalar_one_or_none()

    def get_by_employee_number(self, employee_number: str) -> Professor | None:
        stmt = select(Professor).where(Professor.employee_number == employee_number)
        return self.db.execute(stmt).scalar_one_or_none()

    def list_professors(
        self,
        *,
        search: str | None = None,
        offset: int = 0,
        limit: int = 20,
    ) -> tuple[list[Professor], int]:
        filters = []
        if search:
            pattern = f"%{search.strip()}%"
            filters.append(
                or_(
                    Professor.employee_number.ilike(pattern),
                    Professor.department.ilike(pattern),
                    User.email.ilike(pattern),
                    User.first_name.ilike(pattern),
                    User.last_name.ilike(pattern),
                )
            )

        stmt = (
            select(Professor)
            .join(Professor.user)
            .options(joinedload(Professor.user))
            .where(*filters)
            .order_by(Professor.id)
            .offset(offset)
            .limit(limit)
        )
        count_stmt = (
            select(func.count()).select_from(Professor).join(Professor.user).where(*filters)
        )
        total = self.db.execute(count_stmt).scalar_one()
        items = list(self.db.execute(stmt).unique().scalars().all())
        return items, total

    def create(self, professor: Professor) -> Professor:
        self.db.add(professor)
        self.db.flush()
        return professor

    def delete(self, professor: Professor) -> None:
        self.db.delete(professor)
        self.db.flush()

    def count(self) -> int:
        return self.db.execute(select(func.count()).select_from(Professor)).scalar_one()

    def has_history(self, professor_id: int) -> bool:
        from app.models.absence_justification import AbsenceJustification
        from app.models.attendance import AttendanceSession
        from app.models.course import Course

        course_stmt = (
            select(func.count())
            .select_from(Course)
            .where(Course.professor_id == professor_id)
        )
        if self.db.execute(course_stmt).scalar_one() > 0:
            return True
        session_stmt = (
            select(func.count())
            .select_from(AttendanceSession)
            .where(AttendanceSession.professor_id == professor_id)
        )
        if self.db.execute(session_stmt).scalar_one() > 0:
            return True
        review_stmt = (
            select(func.count())
            .select_from(AbsenceJustification)
            .where(AbsenceJustification.reviewed_by_id == professor_id)
        )
        return self.db.execute(review_stmt).scalar_one() > 0
