from abc import ABC, abstractmethod

from app.ai.schemas.face_detection import FaceDetectionEvent, FaceVerificationResult


class FaceRecognitionInterface(ABC):
    """Contract for a future, externally verified facial recognition provider.

    Implementations must return verification results only. They must never write
    attendance data directly and must not receive unrestricted database access.
    """

    @abstractmethod
    async def verify_detection(
        self, event: FaceDetectionEvent
    ) -> FaceVerificationResult:
        raise NotImplementedError
