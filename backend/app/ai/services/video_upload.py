import logging
import shutil
import subprocess
import tempfile
from contextlib import asynccontextmanager
from pathlib import Path

from fastapi import UploadFile
from starlette.concurrency import run_in_threadpool

from app.core.config import settings
from app.utils.exceptions import (
    BadRequestError,
    PayloadTooLargeError,
    UnsupportedMediaTypeError,
)

logger = logging.getLogger("app.ai.video_upload")

_WEBM_MAGIC = b"\x1a\x45\xdf\xa3"


def _transcode_webm_to_mp4(raw_path: Path, target_path: Path) -> None:
    ffmpeg_bin = shutil.which("ffmpeg")
    if not ffmpeg_bin:
        raw_path.replace(target_path)
        return
    cmd = [
        ffmpeg_bin,
        "-y",
        "-i",
        str(raw_path),
        "-r",
        "24",
        "-c:v",
        "libx264",
        "-preset",
        "veryfast",
        "-crf",
        "28",
        "-vf",
        "scale='min(720,iw)':-2",
        "-movflags",
        "+faststart",
        "-an",
        str(target_path),
    ]
    result = subprocess.run(
        cmd,
        capture_output=True,
        text=True,
        timeout=120,
        check=False,
    )
    if result.returncode != 0 or not target_path.is_file() or target_path.stat().st_size == 0:
        logger.warning(
            "webm_transcode_failed code=%s stderr=%s",
            result.returncode,
            result.stderr[-400:] if result.stderr else "",
        )
        raw_path.replace(target_path)


@asynccontextmanager
async def stored_video_upload(upload: UploadFile):
    filename = upload.filename or ""
    if Path(filename).suffix.lower() != ".mp4":
        await upload.close()
        raise UnsupportedMediaTypeError("Only MP4 videos are accepted")

    try:
        with tempfile.TemporaryDirectory() as temp_dir:
            temp_root = Path(temp_dir)
            raw_path = temp_root / "raw_upload.bin"
            video_path = temp_root / "video.mp4"
            file_size = 0
            header = b""

            with raw_path.open("wb") as output:
                while True:
                    chunk = await upload.read(1024 * 1024)
                    if not chunk:
                        break
                    if len(header) < 4:
                        header += chunk[: 4 - len(header)]
                    file_size += len(chunk)
                    if file_size > settings.AI_VIDEO_MAX_SIZE:
                        raise PayloadTooLargeError(
                            "Video exceeds the maximum allowed size of "
                            f"{settings.AI_VIDEO_MAX_SIZE} bytes"
                        )
                    output.write(chunk)

            if file_size == 0:
                raise BadRequestError("Uploaded file is empty")

            if header.startswith(_WEBM_MAGIC):
                await run_in_threadpool(_transcode_webm_to_mp4, raw_path, video_path)
            else:
                raw_path.replace(video_path)

            yield video_path
    finally:
        await upload.close()
