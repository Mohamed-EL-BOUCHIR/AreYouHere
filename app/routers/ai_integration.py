import secrets

from fastapi import APIRouter, Depends, Header

from app.ai.schemas.face_detection import FaceDetectionEvent, FaceDetectionResponse
from app.ai.services.face_recognition_service import FaceRecognitionService
from app.core.config import settings
from app.utils.exceptions import AIServiceDisabledError, UnauthorizedError

router = APIRouter(prefix="/ai", tags=["AI Integration (disabled)"])


def require_ai_key(x_ai_api_key: str | None = Header(default=None)) -> None:
    if not settings.AI_INTEGRATION_ENABLED:
        raise AIServiceDisabledError("AI integration is disabled")
    expected = settings.AI_INTEGRATION_API_KEY or ""
    if not x_ai_api_key or not secrets.compare_digest(x_ai_api_key, expected):
        raise UnauthorizedError("Invalid AI integration API key")


@router.post(
    "/face-detection",
    response_model=FaceDetectionResponse,
    summary="Receive a facial recognition detection (disabled)",
    description=(
        "Reserved integration endpoint for a future external facial recognition "
        "provider. It is disabled by default, performs no detection, and never marks "
        "attendance automatically. Enable AI_INTEGRATION_ENABLED only after a verified "
        "provider and strict privacy controls are in place."
    ),
    dependencies=[Depends(require_ai_key)],
)
async def receive_face_detection(event: FaceDetectionEvent) -> FaceDetectionResponse:
    return await FaceRecognitionService().process_detection(event)
