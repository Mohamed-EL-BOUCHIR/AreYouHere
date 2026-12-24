import logging
import shutil
import subprocess
from pathlib import Path

from app.core.config import settings

logger = logging.getLogger("app.utils.video_compression")

SESSION_VIDEOS_DIR = "session_videos"


def compress_and_store_session_video(source_path: Path, session_id: int) -> str:
    """Compress a session video with ffmpeg and save it under storage/session_videos/.

    Returns the relative path suitable for storing in AttendanceSession.video_path.
    Falls back to copying the original file if ffmpeg is unavailable or fails.
    """
    relative_path = f"{SESSION_VIDEOS_DIR}/session_{session_id}.mp4"
    target_dir = settings.upload_path / SESSION_VIDEOS_DIR
    target_dir.mkdir(parents=True, exist_ok=True)
    target_path = target_dir / f"session_{session_id}.mp4"
    tmp_path = target_dir / f".session_{session_id}.tmp.mp4"

    ffmpeg_bin = shutil.which("ffmpeg")
    if ffmpeg_bin:
        cmd = [
            ffmpeg_bin,
            "-y",
            "-i",
            str(source_path),
            "-c:v",
            "libx264",
            "-preset",
            "veryfast",
            "-crf",
            "30",
            "-vf",
            "scale='min(720,iw)':-2",
            "-movflags",
            "+faststart",
            "-an",
            str(tmp_path),
        ]
        try:
            result = subprocess.run(
                cmd,
                capture_output=True,
                text=True,
                timeout=120,
                check=False,
            )
            if result.returncode == 0 and tmp_path.is_file() and tmp_path.stat().st_size > 0:
                tmp_path.replace(target_path)
                logger.info(
                    "session_video_compressed session_id=%s src_bytes=%s dst_bytes=%s",
                    session_id,
                    source_path.stat().st_size,
                    target_path.stat().st_size,
                )
                return relative_path
            logger.warning(
                "ffmpeg_compression_failed session_id=%s code=%s stderr=%s",
                session_id,
                result.returncode,
                result.stderr[-500:] if result.stderr else "",
            )
        except (OSError, subprocess.SubprocessError) as exc:
            logger.warning("ffmpeg_compression_error session_id=%s err=%s", session_id, exc)
        finally:
            if tmp_path.exists():
                tmp_path.unlink(missing_ok=True)

    shutil.copy2(source_path, target_path)
    logger.info("session_video_stored_raw session_id=%s", session_id)
    return relative_path
