from sqlalchemy import func, select
from sqlalchemy.orm import Session, joinedload

from app.models.absence_justification import AbsenceJustification
from app.models.attendance import AttendanceRecord, AttendanceSession
from app.models.course import Course
from app.models.enums import JustificationStatus
from app.models.professor import Professor
from app.models.student import Student


class JustificationRepository:
    def __init__(self, db: Session):
        self.db = db

    def _load_options(self) -> tuple:
        return (
            joinedload(AbsenceJustification.student).joinedload(Student.user),
            joinedload(AbsenceJustification.reviewer).joinedload(Professor.user),
            joinedload(AbsenceJustification.attendance_record)
            .joinedload(AttendanceRecord.student)
            .joinedload(Student.user),
            joinedload(AbsenceJustification.attendance_record)
            .joinedload(AttendanceRecord.session)
            .joinedload(AttendanceSession.course),
        )

    def get_by_id(self, justification_id: int) -> AbsenceJustification | None:
        stmt = (
            select(AbsenceJustification)
            .where(AbsenceJustification.id == justification_id)
            .options(*self._load_options())
        )
        return self.db.execute(stmt).unique().scalar_one_or_none()

    def get_by_record(self, record_id: int) -> AbsenceJustification | None:
        stmt = (
            select(AbsenceJustification)
            .where(AbsenceJustification.attendance_record_id == record_id)
            .options(*self._load_options())
        )
        return self.db.execute(stmt).unique().scalar_one_or_none()

    def list_justifications(
        self,
        *,
        student_id: int | None = None,
        professor_id: int | None = None,
        status: JustificationStatus | None = None,
        offset: int = 0,
        limit: int = 20,
    ) -> tuple[list[AbsenceJustification], int]:
        filters = []
        if student_id is not None:
            filters.append(AbsenceJustification.student_id == student_id)
        if status is not None:
            filters.append(AbsenceJustification.status == status)

        stmt = select(AbsenceJustification).options(*self._load_options())
        count_stmt = select(func.count()).select_from(AbsenceJustification)

        if professor_id is not None:
            stmt = stmt.join(
                AttendanceRecord,
                AbsenceJustification.attendance_record_id == AttendanceRecord.id,
            ).join(
                AttendanceSession,
                AttendanceRecord.session_id == AttendanceSession.id,
            ).join(
                Course,
                AttendanceSession.course_id == Course.id,
            )
            count_stmt = count_stmt.join(
                AttendanceRecord,
                AbsenceJustification.attendance_record_id == AttendanceRecord.id,
            ).join(
                AttendanceSession,
                AttendanceRecord.session_id == AttendanceSession.id,
            ).join(
                Course,
                AttendanceSession.course_id == Course.id,
            )
            filters.append(Course.professor_id == professor_id)

        stmt = (
            stmt.where(*filters)
            .order_by(AbsenceJustification.id.desc())
            .offset(offset)
            .limit(limit)
        )
        count_stmt = count_stmt.where(*filters)
        total = self.db.execute(count_stmt).scalar_one()
        items = list(self.db.execute(stmt).unique().scalars().all())
        return items, total

    def create(self, justification: AbsenceJustification) -> AbsenceJustification:
        self.db.add(justification)
        self.db.flush()
        return justification

    def delete(self, justification: AbsenceJustification) -> None:
        self.db.delete(justification)
        self.db.flush()
