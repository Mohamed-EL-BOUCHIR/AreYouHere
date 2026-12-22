from fastapi import APIRouter, Depends, File, Form, UploadFile
from sqlalchemy.orm import Session

from app.ai.schemas.face_detection import FaceDetectionEvent, FaceDetectionResponse
from app.ai.schemas.video_analysis import VideoAnalysisResponse
from app.ai.services.face_recognition_service import FaceRecognitionService
from app.ai.services.video_analysis_service import (
    VideoAnalysisService,
    get_video_analysis_service,
)
from app.database.connection import get_db
from app.dependencies.authorization import get_current_professor
from app.models.professor import Professor
from app.services.attendance_service import AttendanceService
from app.services.automatic_attendance_service import (
    AutomaticAttendanceService,
    get_automatic_attendance_service,
)
from app.utils.exceptions import BadRequestError

router = APIRouter(prefix="/ai", tags=["AI"])


def authorize_face_detection(
    event: FaceDetectionEvent,
    professor: Professor = Depends(get_current_professor),
    db: Session = Depends(get_db),
) -> None:
    session = AttendanceService(db).session_for_face_detection(
        professor, event.session_id
    )
    if event.course_id is not None and event.course_id != session.course_id:
        raise BadRequestError(
            "Detection course does not match the attendance session"
        )


@router.post(
    "/face-detection",
    response_model=FaceDetectionResponse,
    summary="Receive a facial recognition detection (professors only)",
    description=(
        "Reserved integration endpoint for a future facial recognition provider. "
        "Access is limited to authenticated professors assigned to the course of the "
        "attendance session. The session must be active and belongs to that course. "
        "No recognition is performed and attendance is never marked automatically. "
        "While AI_INTEGRATION_ENABLED is false, the endpoint returns 503."
    ),
    responses={
        400: {"description": "Session is not active or course mismatch"},
        401: {"description": "Missing or invalid authentication token"},
        403: {"description": "Professor role required or course not assigned"},
        404: {"description": "Attendance session not found"},
        503: {"description": "AI integration is disabled or not configured"},
    },
    dependencies=[Depends(authorize_face_detection)],
)
async def receive_face_detection(event: FaceDetectionEvent) -> FaceDetectionResponse:
    return await FaceRecognitionService().process_detection(event)


@router.post(
    "/analyze-video",
    response_model=VideoAnalysisResponse,
    summary="Analyze a class video (professors only)",
    description=(
        "Run the internal YuNet + SFace pipeline on an uploaded MP4 video and return "
        "face detection and embedding statistics. When session_id is provided, detected "
        "faces are matched against enrolled students' profile photos, PRESENT/ABSENT "
        "records are applied to the active session after the full video is processed, "
        "and the response includes present, absent, unknown and manual-verification "
        "results. Without session_id, only statistics are returned and no attendance is "
        "modified. ONNX model weights must be installed in AI_MODELS_DIR."
    ),
    responses={
        400: {"description": "Video file is empty or session is not active"},
        401: {"description": "Missing or invalid authentication token"},
        403: {"description": "Professor role required or course not assigned"},
        404: {"description": "Attendance session not found"},
        413: {"description": "Video exceeds the maximum allowed size"},
        415: {"description": "Only MP4 videos are accepted"},
        422: {"description": "Video could not be processed or has no usable frames"},
        503: {"description": "AI models are unavailable"},
    },
)
async def analyze_video(
    file: UploadFile = File(...),
    session_id: int | None = Form(default=None, gt=0),
    professor: Professor = Depends(get_current_professor),
    service: VideoAnalysisService = Depends(get_video_analysis_service),
    attendance_service: AutomaticAttendanceService = Depends(
        get_automatic_attendance_service
    ),
) -> VideoAnalysisResponse:
    if session_id is None:
        return await service.analyze_upload(file)
    return await attendance_service.analyze_upload(file, session_id)
