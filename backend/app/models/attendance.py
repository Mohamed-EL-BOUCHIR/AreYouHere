from __future__ import annotations

from datetime import date, datetime, time
from typing import TYPE_CHECKING

from sqlalchemy import (
    Date,
    DateTime,
    Enum as SAEnum,
    ForeignKey,
    Index,
    String,
    Time,
    UniqueConstraint,
    func,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database.base import Base, TimestampMixin
from app.models.enums import AttendanceStatus, SessionStatus

if TYPE_CHECKING:
    from app.models.absence_justification import AbsenceJustification
    from app.models.course import Course
    from app.models.professor import Professor
    from app.models.student import Student
    from app.models.user import User


class AttendanceSession(Base, TimestampMixin):
    __tablename__ = "attendance_sessions"
    __table_args__ = (
        UniqueConstraint(
            "course_id", "session_date", "start_time", name="uq_session_course_date_start"
        ),
        Index("ix_sessions_course_date", "course_id", "session_date"),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    course_id: Mapped[int] = mapped_column(
        ForeignKey("courses.id", ondelete="CASCADE"), index=True, nullable=False
    )
    professor_id: Mapped[int | None] = mapped_column(
        ForeignKey("professors.id", ondelete="SET NULL"), index=True
    )
    session_date: Mapped[date] = mapped_column(Date, nullable=False)
    start_time: Mapped[time] = mapped_column(Time, nullable=False)
    end_time: Mapped[time | None] = mapped_column(Time)
    status: Mapped[SessionStatus] = mapped_column(
        SAEnum(
            SessionStatus,
            name="session_status",
            native_enum=False,
            values_callable=lambda enum: [item.value for item in enum],
        ),
        default=SessionStatus.SCHEDULED,
        nullable=False,
    )
    closed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    video_path: Mapped[str | None] = mapped_column(String(500))

    course: Mapped[Course] = relationship(back_populates="sessions")
    professor: Mapped[Professor | None] = relationship(back_populates="sessions")
    records: Mapped[list[AttendanceRecord]] = relationship(
        back_populates="session",
        cascade="all, delete-orphan",
        order_by="AttendanceRecord.id",
    )

    @property
    def course_code(self) -> str:
        return self.course.code if self.course is not None else ""

    @property
    def course_name(self) -> str:
        return self.course.name if self.course is not None else ""

    @property
    def has_video(self) -> bool:
        return bool(self.video_path)


class AttendanceRecord(Base, TimestampMixin):
    __tablename__ = "attendance_records"
    __table_args__ = (
        UniqueConstraint("session_id", "student_id", name="uq_record_session_student"),
        Index("ix_records_student_status", "student_id", "status"),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    session_id: Mapped[int] = mapped_column(
        ForeignKey("attendance_sessions.id", ondelete="CASCADE"), index=True, nullable=False
    )
    student_id: Mapped[int] = mapped_column(
        ForeignKey("students.id", ondelete="CASCADE"), index=True, nullable=False
    )
    status: Mapped[AttendanceStatus] = mapped_column(
        SAEnum(
            AttendanceStatus,
            name="attendance_status",
            native_enum=False,
            values_callable=lambda enum: [item.value for item in enum],
        ),
        nullable=False,
    )
    note: Mapped[str | None] = mapped_column(String(500))
    marked_by_id: Mapped[int | None] = mapped_column(
        ForeignKey("users.id", ondelete="SET NULL")
    )
    marked_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), nullable=False
    )
    updated_by_id: Mapped[int | None] = mapped_column(
        ForeignKey("users.id", ondelete="SET NULL")
    )

    session: Mapped[AttendanceSession] = relationship(back_populates="records")
    student: Mapped[Student] = relationship(back_populates="attendance_records")
    marked_by: Mapped[User | None] = relationship(foreign_keys=[marked_by_id])
    updated_by: Mapped[User | None] = relationship(foreign_keys=[updated_by_id])
    justification: Mapped[AbsenceJustification | None] = relationship(
        back_populates="attendance_record", uselist=False
    )

    @property
    def student_number(self) -> str:
        return self.student.student_number if self.student is not None else ""

    @property
    def student_name(self) -> str:
        if self.student is None or self.student.user is None:
            return ""
        return self.student.user.full_name

    @property
    def session_date(self) -> date:
        return self.session.session_date

    @property
    def course_id(self) -> int:
        return self.session.course_id

    @property
    def course_code(self) -> str:
        if self.session is None or self.session.course is None:
            return ""
        return self.session.course.code

    @property
    def course_name(self) -> str:
        if self.session is None or self.session.course is None:
            return ""
        return self.session.course.name

    @property
    def session_has_video(self) -> bool:
        return bool(self.session is not None and self.session.video_path)
