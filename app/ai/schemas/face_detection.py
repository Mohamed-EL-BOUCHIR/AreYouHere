from datetime import datetime
from typing import Any

from pydantic import BaseModel, Field, model_validator


class FaceDetectionEvent(BaseModel):
    detection_id: str = Field(min_length=1, max_length=100)
    student_number: str = Field(min_length=2, max_length=50)
    session_id: int = Field(gt=0)
    course_id: int | None = Field(default=None, gt=0)
    confidence: float = Field(ge=0.0, le=1.0)
    detected_at: datetime
    source: str = Field(min_length=1, max_length=100)
    metadata: dict[str, Any] = Field(default_factory=dict)

    @model_validator(mode="after")
    def validate_provenance(self) -> "FaceDetectionEvent":
        if not self.source.strip():
            raise ValueError("Detection source is required")
        return self


class FaceVerificationResult(BaseModel):
    verified: bool
    student_number: str
    confidence: float
    provider: str
    message: str | None = None


class FaceDetectionResponse(BaseModel):
    detection_id: str
    status: str
    message: str
