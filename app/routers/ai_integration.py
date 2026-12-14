from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.ai.schemas.face_detection import FaceDetectionEvent, FaceDetectionResponse
from app.ai.services.face_recognition_service import FaceRecognitionService
from app.database.connection import get_db
from app.dependencies.authorization import get_current_professor
from app.models.professor import Professor
from app.services.attendance_service import AttendanceService
from app.utils.exceptions import BadRequestError

router = APIRouter(prefix="/ai", tags=["AI Integration (disabled)"])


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
