from pydantic import BaseModel

from app.ai.schemas.attendance_recognition import AttendanceAnalysisResult


class FrameAnalysis(BaseModel):
    frame_index: int
    timestamp: float
    face_count: int
    valid_embeddings: int
    failed_embeddings: int
    detection_time: float
    recognition_time: float


class VideoAnalysisReport(BaseModel):
    video: str
    video_fps: float
    target_fps: int
    frames_read: int
    frames_processed: int
    total_face_detections: int
    valid_embeddings: int
    failed_embeddings: int
    detection_time_seconds: float
    recognition_time_seconds: float
    total_processing_time_seconds: float
    extraction_success_rate: float | None = None
    frames: list[FrameAnalysis]


class VideoAnalysisResponse(BaseModel):
    status: str
    analysis: VideoAnalysisReport
    attendance: AttendanceAnalysisResult | None = None
