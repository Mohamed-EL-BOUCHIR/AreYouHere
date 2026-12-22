import tempfile
from contextlib import asynccontextmanager
from pathlib import Path

from fastapi import UploadFile

from app.core.config import settings
from app.utils.exceptions import (
    BadRequestError,
    PayloadTooLargeError,
    UnsupportedMediaTypeError,
)


@asynccontextmanager
async def stored_video_upload(upload: UploadFile):
    filename = upload.filename or ""
    if Path(filename).suffix.lower() != ".mp4":
        await upload.close()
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

            yield video_path
    finally:
        await upload.close()
