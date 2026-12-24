from datetime import datetime

from pydantic import Field, model_validator

from app.models.enums import JustificationStatus
from app.schemas.attendance import AttendanceRecordRead
from app.schemas.common import ORMModel


class JustificationCreate(ORMModel):
    attendance_record_id: int = Field(gt=0)
    description: str = Field(
        min_length=10,
        max_length=5000,
        examples=["Medical appointment with a signed certificate."],
    )


class JustificationReview(ORMModel):
    status: JustificationStatus = Field(examples=["APPROVED"])
    response: str | None = Field(
        default=None,
        max_length=5000,
        examples=["Certificate accepted"],
    )
    mark_present: bool = False

    @model_validator(mode="after")
    def validate_status(self) -> "JustificationReview":
        if self.status == JustificationStatus.PENDING:
            raise ValueError("status must be APPROVED or REJECTED")
        if self.status == JustificationStatus.REJECTED and not (self.response or "").strip():
            raise ValueError("A rejection reason is required")
        return self


class JustificationRead(ORMModel):
    id: int
    attendance_record_id: int
    student_id: int
    student_number: str
    student_name: str
    description: str
    status: JustificationStatus
    response: str | None
    document_filename: str | None
    document_available: bool
    reviewed_by_id: int | None
    reviewer_name: str | None
    reviewed_at: datetime | None
    submitted_at: datetime
    created_at: datetime
    updated_at: datetime
    attendance_record: AttendanceRecordRead
