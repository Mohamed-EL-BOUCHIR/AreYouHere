from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session, joinedload

from app.models.course import Course
from app.models.professor import Professor


class CourseRepository:
    def __init__(self, db: Session):
        self.db = db

    def get_by_id(self, course_id: int) -> Course | None:
        stmt = (
            select(Course)
            .where(Course.id == course_id)
            .options(
                joinedload(Course.professor).joinedload(Professor.user),
                joinedload(Course.academic_group),
            )
        )
        return self.db.execute(stmt).unique().scalar_one_or_none()

    def get_by_code(self, code: str) -> Course | None:
        stmt = select(Course).where(func.lower(Course.code) == code.lower())
        return self.db.execute(stmt).scalar_one_or_none()

    def list_courses(
        self,
        *,
        search: str | None = None,
        professor_id: int | None = None,
        is_active: bool | None = None,
        offset: int = 0,
        limit: int = 20,
    ) -> tuple[list[Course], int]:
        filters = []
        if professor_id is not None:
            filters.append(Course.professor_id == professor_id)
        if is_active is not None:
            filters.append(Course.is_active == is_active)
        if search:
            pattern = f"%{search.strip()}%"
            filters.append(or_(Course.code.ilike(pattern), Course.name.ilike(pattern)))

        stmt = (
            select(Course)
            .where(*filters)
            .options(
                joinedload(Course.professor).joinedload(Professor.user),
                joinedload(Course.academic_group),
            )
            .order_by(Course.id)
            .offset(offset)
            .limit(limit)
        )
        count_stmt = select(func.count()).select_from(Course).where(*filters)
        total = self.db.execute(count_stmt).scalar_one()
        items = list(self.db.execute(stmt).unique().scalars().all())
        return items, total

    def list_all(self) -> list[Course]:
        stmt = (
            select(Course)
            .options(
                joinedload(Course.professor).joinedload(Professor.user),
                joinedload(Course.academic_group),
            )
            .order_by(Course.code)
        )
        return list(self.db.execute(stmt).unique().scalars().all())

    def list_by_professor(self, professor_id: int) -> list[Course]:
        stmt = (
            select(Course)
            .where(Course.professor_id == professor_id)
            .options(
                joinedload(Course.professor).joinedload(Professor.user),
                joinedload(Course.academic_group),
            )
            .order_by(Course.code)
        )
        return list(self.db.execute(stmt).unique().scalars().all())

    def list_by_group(self, group_id: int) -> list[Course]:
        stmt = (
            select(Course)
            .where(Course.academic_group_id == group_id, Course.is_active.is_(True))
            .order_by(Course.id)
        )
        return list(self.db.execute(stmt).scalars().all())

    def create(self, course: Course) -> Course:
        self.db.add(course)
        self.db.flush()
        return course

    def delete(self, course: Course) -> None:
        self.db.delete(course)
        self.db.flush()

    def count(self) -> int:
        return self.db.execute(select(func.count()).select_from(Course)).scalar_one()

    def has_sessions(self, course_id: int) -> bool:
        from app.models.attendance import AttendanceSession

        stmt = (
            select(func.count())
            .select_from(AttendanceSession)
            .where(AttendanceSession.course_id == course_id)
        )
        return self.db.execute(stmt).scalar_one() > 0
