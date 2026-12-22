from pydantic import BaseModel

from app.models.enums import AttendanceStatus


class AttendanceStudentResult(BaseModel):
    student_id: int
    student_number: str
    student_name: str
    similarity_score: float | None = None
    detected_at: float | None = None
    attendance_record_id: int | None = None
    attendance_status: AttendanceStatus | None = None
    already_recorded: bool = False


class UnknownFaceResult(BaseModel):
    frame_index: int
    timestamp: float
    best_similarity_score: float | None = None


class ManualVerificationResult(BaseModel):
    student_id: int
    student_number: str
    student_name: str
    similarity_score: float | None = None
    detected_at: float | None = None
    reason: str


class AttendanceAnalysisResult(BaseModel):
    session_id: int
    course_id: int
    course_code: str
    present: list[AttendanceStudentResult]
    absent: list[AttendanceStudentResult]
    unknown_faces: list[UnknownFaceResult]
    manual_verification: list[ManualVerificationResult]
