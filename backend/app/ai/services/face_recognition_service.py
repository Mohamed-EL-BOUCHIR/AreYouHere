from app.ai.interfaces.face_recognition_interface import FaceRecognitionInterface
from app.ai.schemas.face_detection import (
    FaceDetectionEvent,
    FaceDetectionResponse,
    FaceVerificationResult,
)
from app.core.config import settings
from app.utils.exceptions import AIServiceDisabledError


class FaceRecognitionService:
    """Integration boundary for a future facial recognition provider.

    This service deliberately performs no detection and never marks attendance.
    A verified provider must be injected and the feature flag enabled before any
    verification can occur. Attendance mutations must be routed through the
    controlled attendance service in a future version.
    """

    def __init__(self, provider: FaceRecognitionInterface | None = None):
        self.provider = provider

    async def process_detection(
        self, event: FaceDetectionEvent
    ) -> FaceDetectionResponse:
        if not settings.AI_INTEGRATION_ENABLED:
            raise AIServiceDisabledError("AI integration is disabled")
        if self.provider is None:
            raise AIServiceDisabledError(
                "No verified facial recognition provider is configured"
            )
        result: FaceVerificationResult = await self.provider.verify_detection(event)
        return FaceDetectionResponse(
            detection_id=event.detection_id,
            status="verified" if result.verified else "rejected",
            message=(
                result.message
                or "Verification processed. Attendance integration is not implemented."
            ),
        )
