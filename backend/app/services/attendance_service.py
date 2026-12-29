from dataclasses import dataclass, field
from datetime import date, datetime, timezone

from sqlalchemy.orm import Session

from app.models.attendance import AttendanceRecord, AttendanceSession
from app.models.course import Course
from app.models.enums import AttendanceStatus, SessionStatus
from app.models.professor import Professor
from app.models.student import Student
from app.repositories.attendance_repository import AttendanceRepository
from app.repositories.course_repository import CourseRepository
from app.repositories.enrollment_repository import EnrollmentRepository
from app.repositories.student_repository import StudentRepository
from app.schemas.attendance import (
    AttendanceMark,
    AttendanceReport,
    AttendanceStats,
    AttendanceUpdate,
    CourseAttendanceStats,
    SessionCreate,
    StudentAttendanceStats,
)
from app.services.notification_service import NotificationService
from app.utils.exceptions import (
    BadRequestError,
    ConflictError,
    ForbiddenError,
    NotFoundError,
)
from app.utils.stats import attendance_metrics


@dataclass
class AutomaticAttendanceOutcome:
    records: dict[int, AttendanceRecord] = field(default_factory=dict)
    existing_student_ids: set[int] = field(default_factory=set)


class AttendanceService:
    def __init__(self, db: Session):
        self.db = db
        self.attendance = AttendanceRepository(db)
        self.courses = CourseRepository(db)
        self.students = StudentRepository(db)
        self.enrollments = EnrollmentRepository(db)
        self.notifications = NotificationService(db)

    def _stats(self, counts: dict[AttendanceStatus, int]) -> AttendanceStats:
        present = counts.get(AttendanceStatus.PRESENT, 0)
        absent = counts.get(AttendanceStatus.ABSENT, 0)
        late = counts.get(AttendanceStatus.LATE, 0)
        total, attendance_rate, absence_rate = attendance_metrics(present, absent, late)
        return AttendanceStats(
            total_records=total,
            present=present,
            absent=absent,
            late=late,
            attendance_rate=attendance_rate,
            absence_rate=absence_rate,
        )

    def _course_for_professor(self, course_id: int, professor: Professor) -> Course:
        course = self.courses.get_by_id(course_id)
        if course is None:
            raise NotFoundError("Course not found")
        if course.professor_id != professor.id:
            raise ForbiddenError("You are not assigned to this course")
        return course

    def _session_for_professor(
        self, session_id: int, professor: Professor, *, with_records: bool = False
    ) -> AttendanceSession:
        session = self.attendance.get_session(session_id, with_records=with_records)
        if session is None:
            raise NotFoundError("Attendance session not found")
        if (
            session.professor_id != professor.id
            or session.course.professor_id != professor.id
        ):
            raise ForbiddenError("You are not authorized to manage this session")
        return session

    def create_session(
        self, professor: Professor, payload: SessionCreate
    ) -> AttendanceSession:
        course = self._course_for_professor(payload.course_id, professor)
        if not course.is_active:
            raise BadRequestError("Cannot create a session for an inactive course")
        existing = self.attendance.get_session_by_slot(
            course.id, payload.session_date, payload.start_time
        )
        if existing is not None:
            raise ConflictError(
                "An attendance session already exists for this course, date and start time"
            )
        session = AttendanceSession(
            course=course,
            professor=professor,
            session_date=payload.session_date,
            start_time=payload.start_time,
            end_time=payload.end_time,
            status=SessionStatus.SCHEDULED,
        )
        self.attendance.create_session(session)
        self.db.commit()
        return self.attendance.get_session(session.id)

    def list_sessions(
        self,
        professor: Professor,
        *,
        course_id: int | None = None,
        status: SessionStatus | None = None,
        date_from: date | None = None,
        date_to: date | None = None,
        offset: int = 0,
        limit: int = 20,
    ) -> tuple[list[AttendanceSession], int]:
        if course_id is not None:
            self._course_for_professor(course_id, professor)
        return self.attendance.list_sessions(
            course_id=course_id,
            professor_id=professor.id,
            status=status,
            date_from=date_from,
            date_to=date_to,
            offset=offset,
            limit=limit,
        )

    def get_session(self, professor: Professor, session_id: int) -> AttendanceSession:
        return self._session_for_professor(session_id, professor, with_records=True)

    def session_for_face_detection(
        self, professor: Professor, session_id: int
    ) -> AttendanceSession:
        session = self._session_for_professor(session_id, professor)
        if session.status != SessionStatus.ACTIVE:
            raise BadRequestError(
                "Face detection is only allowed for active attendance sessions"
            )
        return session

    def start_session(self, professor: Professor, session_id: int) -> AttendanceSession:
        session = self._session_for_professor(session_id, professor)
        if session.status in (SessionStatus.CLOSED, SessionStatus.CANCELLED):
            raise BadRequestError("This session can no longer be started")
        if session.status == SessionStatus.SCHEDULED:
            session.status = SessionStatus.ACTIVE
            self.db.commit()
        return self.attendance.get_session(session.id, with_records=True)

    def close_session(self, professor: Professor, session_id: int) -> AttendanceSession:
        session = self._session_for_professor(session_id, professor)
        if session.status == SessionStatus.CANCELLED:
            raise BadRequestError("This session has been cancelled")
        if session.status != SessionStatus.CLOSED:
            session.status = SessionStatus.CLOSED
            session.closed_at = datetime.now(timezone.utc)
            self.db.commit()
        return self.attendance.get_session(session.id, with_records=True)

    def cancel_session(
        self, professor: Professor, session_id: int
    ) -> AttendanceSession:
        session = self._session_for_professor(session_id, professor)
        if session.status == SessionStatus.CLOSED:
            raise BadRequestError("Closed sessions cannot be cancelled")
        if session.status != SessionStatus.CANCELLED:
            session.status = SessionStatus.CANCELLED
            session.closed_at = datetime.now(timezone.utc)
            self.db.commit()
        return self.attendance.get_session(session.id, with_records=True)

    def delete_session(self, professor: Professor, session_id: int) -> None:
        session = self._session_for_professor(session_id, professor, with_records=True)
        if session.status == SessionStatus.CLOSED:
            raise BadRequestError("Closed sessions cannot be deleted")
        video_path = session.video_path
        self.db.delete(session)
        self.db.commit()
        if video_path:
            from app.utils.file_storage import resolve_document

            try:
                resolve_document(video_path).unlink(missing_ok=True)
            except Exception:
                pass

    def mark_attendance(
        self, professor: Professor, session_id: int, payload: AttendanceMark
    ) -> AttendanceRecord:
        session = self._session_for_professor(session_id, professor)
        if session.status != SessionStatus.ACTIVE:
            raise BadRequestError("Attendance can only be marked in an active session")
        student = self.students.get_by_id(payload.student_id)
        if student is None:
            raise NotFoundError("Student not found")
        if not self.enrollments.exists(student.id, session.course_id):
            raise BadRequestError("Student is not enrolled in this course")
        existing = self.attendance.get_record_for_session_student(session.id, student.id)
        if existing is not None:
            raise ConflictError(
                "An attendance record already exists for this student in this session"
            )
        record = AttendanceRecord(
            session_id=session.id,
            student_id=student.id,
            status=payload.status,
            note=payload.note,
            marked_by_id=professor.user_id,
        )
        self.attendance.create_record(record)
        self.notifications.notify_attendance(
            student.user_id,
            status=payload.status,
            course_code=session.course_code,
            session_date=session.session_date,
            record_id=record.id,
        )
        self.db.commit()
        return self.attendance.get_record(record.id)

    def record_automatic_attendance(
        self,
        professor: Professor,
        session: AttendanceSession,
        *,
        present: dict[int, tuple[float, float]],
        absent_student_ids: set[int] | None = None,
        manual_student_ids: set[int] | None = None,
    ) -> AutomaticAttendanceOutcome:
        if session.status != SessionStatus.ACTIVE:
            raise BadRequestError("Attendance can only be marked in an active session")

        absent_ids = absent_student_ids or set()
        manual_ids = manual_student_ids or set()
        existing = {record.student_id: record for record in session.records}
        outcome = AutomaticAttendanceOutcome(
            records=dict(existing),
            existing_student_ids=set(existing),
        )

        for student in self.students.list_by_course(session.course_id):
            if student.id in existing:
                continue

            if student.id in present:
                similarity_score, detected_at = present[student.id]
                status = AttendanceStatus.PRESENT
                note = (
                    f"AI detected (similarity {similarity_score:.3f}, "
                    f"video_time {detected_at:.3f}s)"
                )
            elif student.id in absent_ids and student.id not in manual_ids:
                status = AttendanceStatus.ABSENT
                note = "Not detected by AI video analysis"
            else:
                continue

            record = AttendanceRecord(
                session_id=session.id,
                student_id=student.id,
                status=status,
                note=note,
                marked_by_id=professor.user_id,
            )
            self.attendance.create_record(record)
            self.notifications.notify_attendance(
                student.user_id,
                status=status,
                course_code=session.course_code,
                session_date=session.session_date,
                record_id=record.id,
            )
            outcome.records[student.id] = record

        self.db.commit()
        return outcome

    def update_record(
        self,
        professor: Professor,
        record_id: int,
        payload: AttendanceUpdate,
    ) -> AttendanceRecord:
        record = self.attendance.get_record(record_id)
        if record is None:
            raise NotFoundError("Attendance record not found")
        session = record.session
        if session.course.professor_id != professor.id:
            raise ForbiddenError("You are not authorized to modify this record")
        if session.status != SessionStatus.ACTIVE:
            raise BadRequestError("Only records in active sessions can be updated")

        data = payload.model_dump(exclude_unset=True)
        status_changed = False
        if "status" in data and data["status"] is not None:
            status_changed = data["status"] != record.status
            record.status = data["status"]
        if "note" in data:
            record.note = data["note"]
        record.updated_by_id = professor.user_id
        if status_changed:
            self.notifications.notify_attendance(
                record.student.user_id,
                status=record.status,
                course_code=session.course_code,
                session_date=session.session_date,
                record_id=record.id,
            )
        self.db.commit()
        return self.attendance.get_record(record.id)

    def list_records(
        self,
        professor: Professor,
        *,
        course_id: int | None = None,
        student_id: int | None = None,
        session_id: int | None = None,
        status: AttendanceStatus | None = None,
        date_from: date | None = None,
        date_to: date | None = None,
        offset: int = 0,
        limit: int = 20,
    ) -> tuple[list[AttendanceRecord], int]:
        if course_id is not None:
            self._course_for_professor(course_id, professor)
        if session_id is not None:
            self._session_for_professor(session_id, professor)
        return self.attendance.list_records(
            course_id=course_id,
            student_id=student_id,
            session_id=session_id,
            professor_id=professor.id,
            status=status,
            date_from=date_from,
            date_to=date_to,
            offset=offset,
            limit=limit,
        )

    def report(
        self,
        professor: Professor,
        *,
        course_id: int | None = None,
        date_from: date | None = None,
        date_to: date | None = None,
    ) -> AttendanceReport:
        if course_id is not None:
            self._course_for_professor(course_id, professor)
        overall = self._stats(
            self.attendance.status_counts(
                course_id=course_id,
                professor_id=professor.id,
                date_from=date_from,
                date_to=date_to,
            )
        )
        per_course = []
        for course in self.courses.list_by_professor(professor.id):
            if course_id is not None and course.id != course_id:
                continue
            stats = self._stats(
                self.attendance.status_counts(
                    course_id=course.id,
                    professor_id=professor.id,
                    date_from=date_from,
                    date_to=date_to,
                )
            )
            per_course.append(
                CourseAttendanceStats(
                    course_id=course.id,
                    course_code=course.code,
                    course_name=course.name,
                    **stats.model_dump(),
                )
            )
        return AttendanceReport(overall=overall, per_course=per_course)

    def student_records(
        self,
        student: Student,
        *,
        course_id: int | None = None,
        status: AttendanceStatus | None = None,
        date_from: date | None = None,
        date_to: date | None = None,
        offset: int = 0,
        limit: int = 20,
    ) -> tuple[list[AttendanceRecord], int]:
        return self.attendance.list_records(
            course_id=course_id,
            student_id=student.id,
            status=status,
            date_from=date_from,
            date_to=date_to,
            offset=offset,
            limit=limit,
        )

    def student_stats(self, student: Student) -> StudentAttendanceStats:
        overall = self._stats(
            self.attendance.status_counts(student_id=student.id)
        )
        per_course = []
        for enrollment in self.enrollments.list_by_student(student.id):
            course = enrollment.course
            stats = self._stats(
                self.attendance.status_counts(
                    student_id=student.id, course_id=course.id
                )
            )
            per_course.append(
                CourseAttendanceStats(
                    course_id=course.id,
                    course_code=course.code,
                    course_name=course.name,
                    **stats.model_dump(),
                )
            )
        return StudentAttendanceStats(overall=overall, per_course=per_course)
