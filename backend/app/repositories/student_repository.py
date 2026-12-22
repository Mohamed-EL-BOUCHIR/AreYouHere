from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session, joinedload

from app.models.student import Student
from app.models.user import User


class StudentRepository:
    def __init__(self, db: Session):
        self.db = db

    def get_by_id(self, student_id: int) -> Student | None:
        stmt = (
            select(Student)
            .where(Student.id == student_id)
            .options(
                joinedload(Student.user),
                joinedload(Student.academic_group),
            )
        )
        return self.db.execute(stmt).unique().scalar_one_or_none()

    def get_by_user_id(self, user_id: int) -> Student | None:
        stmt = (
            select(Student)
            .where(Student.user_id == user_id)
            .options(
                joinedload(Student.user),
                joinedload(Student.academic_group),
            )
        )
        return self.db.execute(stmt).unique().scalar_one_or_none()

    def get_by_number(self, student_number: str) -> Student | None:
        stmt = select(Student).where(Student.student_number == student_number)
        return self.db.execute(stmt).scalar_one_or_none()

    def list_students(
        self,
        *,
        search: str | None = None,
        group_id: int | None = None,
        offset: int = 0,
        limit: int = 20,
    ) -> tuple[list[Student], int]:
        filters = []
        if group_id is not None:
            filters.append(Student.academic_group_id == group_id)

        stmt = (
            select(Student)
            .join(Student.user)
            .options(joinedload(Student.user), joinedload(Student.academic_group))
        )
        count_stmt = select(func.count()).select_from(Student).join(Student.user)

        if search:
            pattern = f"%{search.strip()}%"
            condition = or_(
                Student.student_number.ilike(pattern),
                User.email.ilike(pattern),
                User.first_name.ilike(pattern),
                User.last_name.ilike(pattern),
            )
            filters.append(condition)

        stmt = stmt.where(*filters).order_by(Student.id).offset(offset).limit(limit)
        count_stmt = count_stmt.where(*filters)
        total = self.db.execute(count_stmt).scalar_one()
        items = list(self.db.execute(stmt).unique().scalars().all())
        return items, total

    def create(self, student: Student) -> Student:
        self.db.add(student)
        self.db.flush()
        return student

    def delete(self, student: Student) -> None:
        self.db.delete(student)
        self.db.flush()

    def count(self) -> int:
        return self.db.execute(select(func.count()).select_from(Student)).scalar_one()

    def has_history(self, student_id: int) -> bool:
        from app.models.absence_justification import AbsenceJustification
        from app.models.attendance import AttendanceRecord
        from app.models.enrollment import Enrollment

        for model, column in (
            (Enrollment, Enrollment.student_id),
            (AttendanceRecord, AttendanceRecord.student_id),
            (AbsenceJustification, AbsenceJustification.student_id),
        ):
            stmt = select(func.count()).select_from(model).where(column == student_id)
            if self.db.execute(stmt).scalar_one() > 0:
                return True
        return False

    def list_by_course(self, course_id: int) -> list[Student]:
        from app.models.enrollment import Enrollment

        stmt = (
            select(Student)
            .join(Enrollment, Enrollment.student_id == Student.id)
            .where(Enrollment.course_id == course_id)
            .options(joinedload(Student.user), joinedload(Student.academic_group))
            .order_by(Student.student_number)
        )
        return list(self.db.execute(stmt).unique().scalars().all())
