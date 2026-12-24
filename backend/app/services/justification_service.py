from datetime import datetime, timezone

from sqlalchemy.orm import Session

from app.models.absence_justification import AbsenceJustification
from app.models.attendance import AttendanceRecord
from app.models.enums import (
    AttendanceStatus,
    JustificationStatus,
    NotificationType,
    Role,
)
from app.models.professor import Professor
from app.models.student import Student
from app.models.user import User
from app.repositories.attendance_repository import AttendanceRepository
from app.repositories.justification_repository import JustificationRepository
from app.repositories.professor_repository import ProfessorRepository
from app.repositories.student_repository import StudentRepository
from app.repositories.user_repository import UserRepository
from app.schemas.justification import JustificationReview
from app.services.notification_service import NotificationService
from app.utils.exceptions import (
    BadRequestError,
    ConflictError,
    ForbiddenError,
    NotFoundError,
)
from app.utils.files import StoredDocument, delete_document, save_document


class JustificationService:
    def __init__(self, db: Session):
        self.db = db
        self.justifications = JustificationRepository(db)
        self.attendance = AttendanceRepository(db)
        self.students = StudentRepository(db)
        self.professors = ProfessorRepository(db)
        self.users = UserRepository(db)
        self.notifications = NotificationService(db)

    def get(self, justification_id: int) -> AbsenceJustification:
        justification = self.justifications.get_by_id(justification_id)
        if justification is None:
            raise NotFoundError("Justification not found")
        return justification

    def submit(
        self,
        student: Student,
        *,
        attendance_record_id: int,
        description: str,
        file_data: bytes | None = None,
        original_filename: str | None = None,
    ) -> AbsenceJustification:
        record = self.attendance.get_record(attendance_record_id)
        if record is None:
            raise NotFoundError("Attendance record not found")
        if record.student_id != student.id:
            raise ForbiddenError("You can only justify your own attendance records")
        if record.status not in (AttendanceStatus.ABSENT, AttendanceStatus.LATE):
            raise BadRequestError("Only absence or late records can be justified")
        if self.justifications.get_by_record(record.id) is not None:
            raise ConflictError("A justification already exists for this attendance record")

        stored: StoredDocument | None = None
        if file_data is not None:
            stored = save_document(file_data, original_filename=original_filename)

        try:
            justification = AbsenceJustification(
                attendance_record=record,
                student=student,
                description=description.strip(),
                status=JustificationStatus.PENDING,
                document_path=stored.relative_path if stored else None,
                document_filename=stored.filename if stored else None,
                document_content_type=stored.content_type if stored else None,
            )
            self.justifications.create(justification)
            self._notify_submission(justification, record)
            self.db.commit()
        except Exception:
            self.db.rollback()
            if stored is not None:
                delete_document(stored.relative_path)
            raise
        return self.get(justification.id)

    def _notify_submission(
        self, justification: AbsenceJustification, record: AttendanceRecord
    ) -> None:
        course = record.session.course
        message = (
            f"{justification.student.student_number} submitted an absence justification "
            f"for {course.code} on {record.session.session_date.isoformat()}."
        )
        if course.professor_id is not None:
            professor = self.professors.get_by_id(course.professor_id)
            if professor is not None:
                self.notifications.create(
                    professor.user_id,
                    title="New absence justification",
                    message=message,
                    notification_type=NotificationType.JUSTIFICATION_SUBMITTED,
                    related_id=justification.id,
                )
                return
        admins, _ = self.users.list_users(role=Role.ADMIN, limit=100)
        for admin in admins:
            self.notifications.create(
                admin.id,
                title="New absence justification",
                message=message,
                notification_type=NotificationType.JUSTIFICATION_SUBMITTED,
                related_id=justification.id,
            )

    def _professor_for(self, user: User) -> Professor:
        professor = self.professors.get_by_user_id(user.id)
        if professor is None:
            raise NotFoundError("Professor profile not found")
        return professor

    def _can_view(self, user: User, justification: AbsenceJustification) -> bool:
        if user.role == Role.ADMIN:
            return True
        if user.role == Role.PROFESSOR:
            professor = self.professors.get_by_user_id(user.id)
            return (
                professor is not None
                and justification.attendance_record.session.course.professor_id
                == professor.id
            )
        student = self.students.get_by_user_id(user.id)
        return student is not None and justification.student_id == student.id

    def get_for_actor(self, user: User, justification_id: int) -> AbsenceJustification:
        justification = self.get(justification_id)
        if not self._can_view(user, justification):
            raise ForbiddenError("You cannot access this justification")
        return justification

    def list_student(
        self,
        student: Student,
        *,
        status: JustificationStatus | None = None,
        offset: int = 0,
        limit: int = 20,
    ) -> tuple[list[AbsenceJustification], int]:
        return self.justifications.list_justifications(
            student_id=student.id, status=status, offset=offset, limit=limit
        )

    def list_reviewer(
        self,
        user: User,
        *,
        status: JustificationStatus | None = None,
        offset: int = 0,
        limit: int = 20,
    ) -> tuple[list[AbsenceJustification], int]:
        if user.role == Role.ADMIN:
            return self.justifications.list_justifications(
                status=status, offset=offset, limit=limit
            )
        professor = self._professor_for(user)
        return self.justifications.list_justifications(
            professor_id=professor.id, status=status, offset=offset, limit=limit
        )

    def review(
        self,
        professor: Professor,
        justification_id: int,
        payload: JustificationReview,
    ) -> AbsenceJustification:
        justification = self.get(justification_id)
        course = justification.attendance_record.session.course
        if course.professor_id != professor.id:
            raise ForbiddenError("You are not authorized to review this justification")
        if justification.status != JustificationStatus.PENDING:
            raise ConflictError("This justification has already been reviewed")

        justification.status = payload.status
        justification.response = (
            payload.response.strip() if payload.response else None
        )
        justification.reviewer = professor
        justification.reviewed_at = datetime.now(timezone.utc)

        approved = payload.status == JustificationStatus.APPROVED
        if approved and payload.mark_present:
            justification.attendance_record.status = AttendanceStatus.PRESENT
            justification.attendance_record.updated_by_id = professor.user_id
        notification_type = (
            NotificationType.JUSTIFICATION_APPROVED
            if approved
            else NotificationType.JUSTIFICATION_REJECTED
        )
        message = (
            f"Your absence justification for {course.code} on "
            f"{justification.attendance_record.session.session_date.isoformat()} "
            f"was {payload.status.value.lower()}."
        )
        if payload.response:
            message = f"{message} Response: {payload.response.strip()}"
        self.notifications.create(
            justification.student.user_id,
            title=f"Justification {payload.status.value.lower()}",
            message=message,
            notification_type=notification_type,
            related_id=justification.id,
        )
        self.db.commit()
        return self.get(justification.id)

    def cancel(self, student: Student, justification_id: int) -> None:
        justification = self.get(justification_id)
        if justification.student_id != student.id:
            raise ForbiddenError("You can only cancel your own justifications")
        if justification.status != JustificationStatus.PENDING:
            raise BadRequestError("Only pending justifications can be cancelled")
        document_path = justification.document_path
        self.justifications.delete(justification)
        self.db.commit()
        delete_document(document_path)
