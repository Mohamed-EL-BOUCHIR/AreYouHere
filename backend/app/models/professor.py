from __future__ import annotations

from typing import TYPE_CHECKING

from sqlalchemy import ForeignKey, String
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database.base import Base, TimestampMixin

if TYPE_CHECKING:
    from app.models.absence_justification import AbsenceJustification
    from app.models.attendance import AttendanceSession
    from app.models.course import Course
    from app.models.user import User


class Professor(Base, TimestampMixin):
    __tablename__ = "professors"

    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(
        ForeignKey("users.id", ondelete="CASCADE"), unique=True, nullable=False
    )
    employee_number: Mapped[str] = mapped_column(
        String(50), unique=True, index=True, nullable=False
    )
    department: Mapped[str | None] = mapped_column(String(150))

    user: Mapped[User] = relationship(back_populates="professor")
    courses: Mapped[list[Course]] = relationship(back_populates="professor")
    sessions: Mapped[list[AttendanceSession]] = relationship(back_populates="professor")
    reviewed_justifications: Mapped[list[AbsenceJustification]] = relationship(
        back_populates="reviewer"
    )
