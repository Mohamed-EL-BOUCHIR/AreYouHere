from datetime import date, datetime, time

from pydantic import Field, model_validator

from app.models.enums import AttendanceStatus, SessionStatus
from app.schemas.common import ORMModel


class SessionCreate(ORMModel):
    course_id: int = Field(gt=0, examples=[1])
    session_date: date = Field(examples=["2026-09-01"])
    start_time: time = Field(examples=["09:00:00"])
    end_time: time | None = None

    @model_validator(mode="after")
    def validate_times(self) -> "SessionCreate":
        if self.end_time is not None and self.end_time <= self.start_time:
            raise ValueError("end_time must be after start_time")
        return self


class SessionRead(ORMModel):
    id: int
    course_id: int
    course_code: str
    course_name: str
    session_has_video: bool = False
    professor_id: int | None
    session_date: date
    start_time: time
    end_time: time | None
    status: SessionStatus
    closed_at: datetime | None
    has_video: bool = False
    created_at: datetime
    updated_at: datetime


class SessionDetail(SessionRead):
    records: list["AttendanceRecordRead"] = []


class AttendanceMark(ORMModel):
    student_id: int = Field(gt=0, examples=[1])
    status: AttendanceStatus = Field(examples=["PRESENT"])
    note: str | None = Field(default=None, max_length=500)


class AttendanceUpdate(ORMModel):
    status: AttendanceStatus | None = None
    note: str | None = Field(default=None, max_length=500)


class AttendanceRecordRead(ORMModel):
    id: int
    session_id: int
    student_id: int
    student_number: str
    student_name: str
    status: AttendanceStatus
    note: str | None
    marked_by_id: int | None
    marked_at: datetime
    updated_by_id: int | None
    updated_at: datetime
    session_date: date
    course_id: int
    course_code: str
    course_name: str
    session_has_video: bool = False


class AttendanceStats(ORMModel):
    total_records: int
    present: int
    absent: int
    late: int
    attendance_rate: float
    absence_rate: float


class CourseAttendanceStats(AttendanceStats):
    course_id: int
    course_code: str
    course_name: str
    session_has_video: bool = False


class StudentAttendanceStats(ORMModel):
    overall: AttendanceStats
    per_course: list[CourseAttendanceStats]


class AttendanceReport(ORMModel):
    overall: AttendanceStats
    per_course: list[CourseAttendanceStats]
