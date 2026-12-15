from sqlalchemy import func, select
from sqlalchemy.orm import Session, joinedload

from app.models.course import Course
from app.models.enrollment import Enrollment
from app.models.professor import Professor
from app.models.student import Student


class EnrollmentRepository:
    def __init__(self, db: Session):
        self.db = db

    def get_by_id(self, enrollment_id: int) -> Enrollment | None:
        return self.db.get(Enrollment, enrollment_id)

    def get(self, student_id: int, course_id: int) -> Enrollment | None:
        stmt = select(Enrollment).where(
            Enrollment.student_id == student_id,
            Enrollment.course_id == course_id,
        )
        return self.db.execute(stmt).scalar_one_or_none()

    def exists(self, student_id: int, course_id: int) -> bool:
        stmt = select(func.count()).select_from(Enrollment).where(
            Enrollment.student_id == student_id,
            Enrollment.course_id == course_id,
        )
        return self.db.execute(stmt).scalar_one() > 0

    def list_by_course(self, course_id: int) -> list[Enrollment]:
        stmt = (
            select(Enrollment)
            .where(Enrollment.course_id == course_id)
            .options(
                joinedload(Enrollment.student).joinedload(Student.user),
                joinedload(Enrollment.student).joinedload(Student.academic_group),
                joinedload(Enrollment.course),
            )
            .order_by(Enrollment.id)
        )
        return list(self.db.execute(stmt).unique().scalars().all())

    def list_by_student(self, student_id: int) -> list[Enrollment]:
        stmt = (
            select(Enrollment)
            .where(Enrollment.student_id == student_id)
            .options(
                joinedload(Enrollment.course)
                .joinedload(Course.professor)
                .joinedload(Professor.user)
            )
            .order_by(Enrollment.id)
        )
        return list(self.db.execute(stmt).unique().scalars().all())

    def create(self, enrollment: Enrollment) -> Enrollment:
        self.db.add(enrollment)
        self.db.flush()
        return enrollment

    def delete(self, enrollment: Enrollment) -> None:
        self.db.delete(enrollment)
        self.db.flush()

    def count(self) -> int:
        return self.db.execute(select(func.count()).select_from(Enrollment)).scalar_one()
