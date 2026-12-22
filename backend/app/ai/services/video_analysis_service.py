import logging

import cv2
from fastapi import UploadFile
from starlette.concurrency import run_in_threadpool

from app.ai.schemas.video_analysis import VideoAnalysisResponse
from app.ai.services.video_pipeline import AIModelsUnavailableError, VideoPipeline
from app.ai.services.video_upload import stored_video_upload
from app.utils.exceptions import (
    AIServiceUnavailableError,
    UnprocessableEntityError,
)

logger = logging.getLogger("app.ai.video_analysis")


class VideoAnalysisService:
    """Validates an uploaded video and runs the internal AI pipeline."""

    def __init__(self, pipeline: VideoPipeline | None = None):
        self.pipeline = pipeline or VideoPipeline()

    async def analyze_upload(self, upload: UploadFile) -> VideoAnalysisResponse:
        async with stored_video_upload(upload) as video_path:
            try:
                report = await run_in_threadpool(
                    self.pipeline.process_video, video_path
                )
            except AIModelsUnavailableError as exc:
                logger.warning("ai_models_unavailable: %s", exc)
                raise AIServiceUnavailableError(
                    "AI models are not available"
                ) from exc
            except (OSError, ValueError, cv2.error) as exc:
                logger.warning("ai_video_processing_failed: %s", exc)
                raise UnprocessableEntityError(
                    "Unable to process this video"
                ) from exc

            if report["frames_processed"] == 0:
                raise UnprocessableEntityError(
                    "No usable frames found in the video"
                )

            return VideoAnalysisResponse(status="success", analysis=report)


def get_video_analysis_service() -> VideoAnalysisService:
    return VideoAnalysisService()
