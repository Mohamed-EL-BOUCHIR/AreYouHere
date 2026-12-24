from __future__ import annotations

from typing import TYPE_CHECKING

from sqlalchemy import Boolean, ForeignKey, Integer, String
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database.base import Base, TimestampMixin

if TYPE_CHECKING:
    from app.models.academic_group import AcademicGroup
    from app.models.attendance import AttendanceSession
    from app.models.enrollment import Enrollment
    from app.models.professor import Professor


class Course(Base, TimestampMixin):
    __tablename__ = "courses"

    id: Mapped[int] = mapped_column(primary_key=True)
    code: Mapped[str] = mapped_column(String(30), unique=True, index=True, nullable=False)
    name: Mapped[str] = mapped_column(String(200), nullable=False)
    description: Mapped[str | None] = mapped_column(String(1000))
    credits: Mapped[int] = mapped_column(Integer, default=0, nullable=False)
    is_active: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)
    professor_id: Mapped[int | None] = mapped_column(
        ForeignKey("professors.id", ondelete="SET NULL"), index=True
    )
    academic_group_id: Mapped[int | None] = mapped_column(
        ForeignKey("academic_groups.id", ondelete="SET NULL"), index=True
    )

    professor: Mapped[Professor | None] = relationship(back_populates="courses")
    academic_group: Mapped[AcademicGroup | None] = relationship()
    enrollments: Mapped[list[Enrollment]] = relationship(
        back_populates="course", cascade="all, delete-orphan"
    )
    sessions: Mapped[list[AttendanceSession]] = relationship(
        back_populates="course", cascade="all, delete-orphan"
    )

    @property
    def professor_name(self) -> str | None:
        if self.professor is None or self.professor.user is None:
            return None
        return self.professor.user.full_name

    @property
    def academic_group_name(self) -> str | None:
        if self.academic_group is None:
            return None
        return self.academic_group.name
