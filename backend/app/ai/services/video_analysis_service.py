import logging
import tempfile
from pathlib import Path

import cv2
from fastapi import UploadFile
from starlette.concurrency import run_in_threadpool

from app.ai.schemas.video_analysis import VideoAnalysisResponse
from app.ai.services.video_pipeline import AIModelsUnavailableError, VideoPipeline
from app.core.config import settings
from app.utils.exceptions import (
    AIServiceUnavailableError,
    BadRequestError,
    PayloadTooLargeError,
    UnprocessableEntityError,
    UnsupportedMediaTypeError,
)

logger = logging.getLogger("app.ai.video_analysis")


class VideoAnalysisService:
    """Validates an uploaded video and runs the internal AI pipeline."""

    def __init__(self, pipeline: VideoPipeline | None = None):
        self.pipeline = pipeline or VideoPipeline()

    async def analyze_upload(self, upload: UploadFile) -> VideoAnalysisResponse:
        filename = upload.filename or ""
        if Path(filename).suffix.lower() != ".mp4":
            raise UnsupportedMediaTypeError("Only MP4 videos are accepted")

        try:
            with tempfile.TemporaryDirectory() as temp_dir:
                video_path = Path(temp_dir) / "video.mp4"
                file_size = 0

                with video_path.open("wb") as output:
                    while True:
                        chunk = await upload.read(1024 * 1024)
                        if not chunk:
                            break
                        file_size += len(chunk)
                        if file_size > settings.AI_VIDEO_MAX_SIZE:
                            raise PayloadTooLargeError(
                                "Video exceeds the maximum allowed size of "
                                f"{settings.AI_VIDEO_MAX_SIZE} bytes"
                            )
                        output.write(chunk)

                if file_size == 0:
                    raise BadRequestError("Uploaded file is empty")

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
        finally:
            await upload.close()


def get_video_analysis_service() -> VideoAnalysisService:
    return VideoAnalysisService()
