from sqlalchemy.orm import Session

from app.models.enums import AttendanceStatus
from app.repositories.attendance_repository import AttendanceRepository
from app.repositories.course_repository import CourseRepository
from app.repositories.professor_repository import ProfessorRepository
from app.repositories.student_repository import StudentRepository
from app.schemas.admin import DashboardStats
from app.utils.stats import attendance_metrics


class AdminService:
    def __init__(self, db: Session):
        self.db = db
        self.students = StudentRepository(db)
        self.professors = ProfessorRepository(db)
        self.courses = CourseRepository(db)
        self.attendance = AttendanceRepository(db)

    def dashboard(self) -> DashboardStats:
        counts = self.attendance.status_counts()
        present = counts.get(AttendanceStatus.PRESENT, 0)
        absent = counts.get(AttendanceStatus.ABSENT, 0)
        late = counts.get(AttendanceStatus.LATE, 0)
        total, attendance_rate, absence_rate = attendance_metrics(present, absent, late)
        return DashboardStats(
            total_students=self.students.count(),
            total_professors=self.professors.count(),
            total_courses=self.courses.count(),
            total_sessions=self.attendance.count_sessions(),
            total_attendance_records=total,
            total_absences=absent,
            present=present,
            absent=absent,
            late=late,
            attendance_rate=attendance_rate,
            absence_rate=absence_rate,
        )
