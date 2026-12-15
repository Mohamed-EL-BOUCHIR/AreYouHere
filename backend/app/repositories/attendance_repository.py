from datetime import date

from sqlalchemy import func, select
from sqlalchemy.orm import Session, joinedload, selectinload

from app.models.attendance import AttendanceRecord, AttendanceSession
from app.models.course import Course
from app.models.enums import AttendanceStatus, SessionStatus
from app.models.student import Student


class AttendanceRepository:
    def __init__(self, db: Session):
        self.db = db

    def get_session(self, session_id: int, *, with_records: bool = False) -> AttendanceSession | None:
        stmt = (
            select(AttendanceSession)
            .where(AttendanceSession.id == session_id)
            .options(
                joinedload(AttendanceSession.course),
                joinedload(AttendanceSession.professor),
            )
        )
        if with_records:
            stmt = stmt.options(
                selectinload(AttendanceSession.records)
                .joinedload(AttendanceRecord.student)
                .joinedload(Student.user)
            )
        return self.db.execute(stmt).unique().scalar_one_or_none()

    def get_session_by_slot(
        self, course_id: int, session_date: date, start_time
    ) -> AttendanceSession | None:
        stmt = select(AttendanceSession).where(
            AttendanceSession.course_id == course_id,
            AttendanceSession.session_date == session_date,
            AttendanceSession.start_time == start_time,
        )
        return self.db.execute(stmt).scalar_one_or_none()

    def list_sessions(
        self,
        *,
        course_id: int | None = None,
        professor_id: int | None = None,
        status: SessionStatus | None = None,
        date_from: date | None = None,
        date_to: date | None = None,
        offset: int = 0,
        limit: int = 20,
    ) -> tuple[list[AttendanceSession], int]:
        filters = []
        if course_id is not None:
            filters.append(AttendanceSession.course_id == course_id)
        if professor_id is not None:
            filters.append(AttendanceSession.professor_id == professor_id)
        if status is not None:
            filters.append(AttendanceSession.status == status)
        if date_from is not None:
            filters.append(AttendanceSession.session_date >= date_from)
        if date_to is not None:
            filters.append(AttendanceSession.session_date <= date_to)

        stmt = (
            select(AttendanceSession)
            .where(*filters)
            .options(joinedload(AttendanceSession.course))
            .order_by(
                AttendanceSession.session_date.desc(), AttendanceSession.start_time.desc()
            )
            .offset(offset)
            .limit(limit)
        )
        count_stmt = (
            select(func.count()).select_from(AttendanceSession).where(*filters)
        )
        total = self.db.execute(count_stmt).scalar_one()
        items = list(self.db.execute(stmt).unique().scalars().all())
        return items, total

    def create_session(self, session_obj: AttendanceSession) -> AttendanceSession:
        self.db.add(session_obj)
        self.db.flush()
        return session_obj

    def get_record(self, record_id: int) -> AttendanceRecord | None:
        stmt = (
            select(AttendanceRecord)
            .where(AttendanceRecord.id == record_id)
            .options(
                joinedload(AttendanceRecord.student).joinedload(Student.user),
                joinedload(AttendanceRecord.session).joinedload(AttendanceSession.course),
            )
        )
        return self.db.execute(stmt).unique().scalar_one_or_none()

    def get_record_for_session_student(
        self, session_id: int, student_id: int
    ) -> AttendanceRecord | None:
        stmt = select(AttendanceRecord).where(
            AttendanceRecord.session_id == session_id,
            AttendanceRecord.student_id == student_id,
        )
        return self.db.execute(stmt).scalar_one_or_none()

    def create_record(self, record: AttendanceRecord) -> AttendanceRecord:
        self.db.add(record)
        self.db.flush()
        return record

    def delete_record(self, record: AttendanceRecord) -> None:
        self.db.delete(record)
        self.db.flush()

    def _record_filters(
        self,
        *,
        course_id: int | None = None,
        student_id: int | None = None,
        session_id: int | None = None,
        professor_id: int | None = None,
        status: AttendanceStatus | None = None,
        date_from: date | None = None,
        date_to: date | None = None,
    ) -> list:
        filters = []
        if course_id is not None:
            filters.append(AttendanceSession.course_id == course_id)
        if student_id is not None:
            filters.append(AttendanceRecord.student_id == student_id)
        if session_id is not None:
            filters.append(AttendanceRecord.session_id == session_id)
        if professor_id is not None:
            filters.append(AttendanceSession.professor_id == professor_id)
        if status is not None:
            filters.append(AttendanceRecord.status == status)
        if date_from is not None:
            filters.append(AttendanceSession.session_date >= date_from)
        if date_to is not None:
            filters.append(AttendanceSession.session_date <= date_to)
        return filters

    def list_records(
        self,
        *,
        course_id: int | None = None,
        student_id: int | None = None,
        session_id: int | None = None,
        professor_id: int | None = None,
        status: AttendanceStatus | None = None,
        date_from: date | None = None,
        date_to: date | None = None,
        offset: int = 0,
        limit: int = 20,
    ) -> tuple[list[AttendanceRecord], int]:
        filters = self._record_filters(
            course_id=course_id,
            student_id=student_id,
            session_id=session_id,
            professor_id=professor_id,
            status=status,
            date_from=date_from,
            date_to=date_to,
        )
        stmt = (
            select(AttendanceRecord)
            .join(AttendanceSession, AttendanceRecord.session_id == AttendanceSession.id)
            .where(*filters)
            .options(
                joinedload(AttendanceRecord.student).joinedload(Student.user),
                joinedload(AttendanceRecord.session).joinedload(AttendanceSession.course),
            )
            .order_by(
                AttendanceSession.session_date.desc(), AttendanceRecord.id.desc()
            )
            .offset(offset)
            .limit(limit)
        )
        count_stmt = (
            select(func.count())
            .select_from(AttendanceRecord)
            .join(AttendanceSession, AttendanceRecord.session_id == AttendanceSession.id)
            .where(*filters)
        )
        total = self.db.execute(count_stmt).scalar_one()
        items = list(self.db.execute(stmt).unique().scalars().all())
        return items, total

    def status_counts(
        self,
        *,
        course_id: int | None = None,
        student_id: int | None = None,
        session_id: int | None = None,
        professor_id: int | None = None,
        date_from: date | None = None,
        date_to: date | None = None,
    ) -> dict[AttendanceStatus, int]:
        filters = self._record_filters(
            course_id=course_id,
            student_id=student_id,
            session_id=session_id,
            professor_id=professor_id,
            date_from=date_from,
            date_to=date_to,
        )
        stmt = (
            select(AttendanceRecord.status, func.count())
            .join(AttendanceSession, AttendanceRecord.session_id == AttendanceSession.id)
            .where(*filters)
            .group_by(AttendanceRecord.status)
        )
        rows = self.db.execute(stmt).all()
        counts = {status: 0 for status in AttendanceStatus}
        for status, count in rows:
            counts[status] = count
        return counts

    def student_course_status_counts(
        self, student_id: int
    ) -> list[tuple[int, str, str, AttendanceStatus, int]]:
        stmt = (
            select(
                Course.id,
                Course.code,
                Course.name,
                AttendanceRecord.status,
                func.count(),
            )
            .join(AttendanceSession, AttendanceRecord.session_id == AttendanceSession.id)
            .join(Course, AttendanceSession.course_id == Course.id)
            .where(AttendanceRecord.student_id == student_id)
            .group_by(Course.id, Course.code, Course.name, AttendanceRecord.status)
            .order_by(Course.code)
        )
        return list(self.db.execute(stmt).all())

    def count_sessions(
        self,
        *,
        course_id: int | None = None,
        professor_id: int | None = None,
        status: SessionStatus | None = None,
    ) -> int:
        filters = []
        if course_id is not None:
            filters.append(AttendanceSession.course_id == course_id)
        if professor_id is not None:
            filters.append(AttendanceSession.professor_id == professor_id)
        if status is not None:
            filters.append(AttendanceSession.status == status)
        stmt = select(func.count()).select_from(AttendanceSession).where(*filters)
        return self.db.execute(stmt).scalar_one()
