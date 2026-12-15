from __future__ import annotations

from typing import TYPE_CHECKING

from sqlalchemy import ForeignKey, String
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database.base import Base, TimestampMixin

if TYPE_CHECKING:
    from app.models.absence_justification import AbsenceJustification
    from app.models.academic_group import AcademicGroup
    from app.models.attendance import AttendanceRecord
    from app.models.enrollment import Enrollment
    from app.models.user import User


class Student(Base, TimestampMixin):
    __tablename__ = "students"

    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(
        ForeignKey("users.id", ondelete="CASCADE"), unique=True, nullable=False
    )
    student_number: Mapped[str] = mapped_column(
        String(50), unique=True, index=True, nullable=False
    )
    academic_group_id: Mapped[int | None] = mapped_column(
        ForeignKey("academic_groups.id", ondelete="SET NULL"), index=True
    )

    user: Mapped[User] = relationship(back_populates="student")
    academic_group: Mapped[AcademicGroup | None] = relationship(back_populates="students")
    enrollments: Mapped[list[Enrollment]] = relationship(
        back_populates="student", cascade="all, delete-orphan"
    )
    attendance_records: Mapped[list[AttendanceRecord]] = relationship(
        back_populates="student"
    )
    justifications: Mapped[list[AbsenceJustification]] = relationship(
        back_populates="student"
    )
