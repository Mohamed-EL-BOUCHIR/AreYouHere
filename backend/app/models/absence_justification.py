from __future__ import annotations

from datetime import datetime
from typing import TYPE_CHECKING

from sqlalchemy import DateTime, Enum as SAEnum, ForeignKey, String, Text, func
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database.base import Base, TimestampMixin
from app.models.enums import JustificationStatus

if TYPE_CHECKING:
    from app.models.attendance import AttendanceRecord
    from app.models.professor import Professor
    from app.models.student import Student


class AbsenceJustification(Base, TimestampMixin):
    __tablename__ = "absence_justifications"

    id: Mapped[int] = mapped_column(primary_key=True)
    attendance_record_id: Mapped[int] = mapped_column(
        ForeignKey("attendance_records.id", ondelete="CASCADE"),
        unique=True,
        index=True,
        nullable=False,
    )
    student_id: Mapped[int] = mapped_column(
        ForeignKey("students.id", ondelete="CASCADE"), index=True, nullable=False
    )
    description: Mapped[str] = mapped_column(Text, nullable=False)
    document_path: Mapped[str | None] = mapped_column(String(500))
    document_filename: Mapped[str | None] = mapped_column(String(255))
    document_content_type: Mapped[str | None] = mapped_column(String(100))
    status: Mapped[JustificationStatus] = mapped_column(
        SAEnum(
            JustificationStatus,
            name="justification_status",
            native_enum=False,
            values_callable=lambda enum: [item.value for item in enum],
        ),
        default=JustificationStatus.PENDING,
        nullable=False,
        index=True,
    )
    response: Mapped[str | None] = mapped_column(Text)
    reviewed_by_id: Mapped[int | None] = mapped_column(
        ForeignKey("professors.id", ondelete="SET NULL"), index=True
    )
    reviewed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    submitted_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), nullable=False
    )

    attendance_record: Mapped[AttendanceRecord] = relationship(
        back_populates="justification"
    )
    student: Mapped[Student] = relationship(back_populates="justifications")
    reviewer: Mapped[Professor | None] = relationship(
        back_populates="reviewed_justifications"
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
    def document_available(self) -> bool:
        return self.document_path is not None

    @property
    def reviewer_name(self) -> str | None:
        if self.reviewer is None or self.reviewer.user is None:
            return None
        return self.reviewer.user.full_name
