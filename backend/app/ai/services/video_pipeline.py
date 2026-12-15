import json
import logging
import math
import time
from pathlib import Path
from threading import Lock

import cv2

from app.ai.utils.paths import SFACE_MODEL_FILENAME, YUNET_MODEL_FILENAME
from app.core.config import settings

logger = logging.getLogger("app.ai.pipeline")


class AIModelsUnavailableError(RuntimeError):
    """Raised when the required ONNX model weights are missing or cannot load."""


class VideoPipeline:
    """Face detection (YuNet) and embedding extraction (SFace) pipeline."""

    def __init__(
        self,
        detection_model_path: Path | None = None,
        recognition_model_path: Path | None = None,
        *,
        target_fps: int | None = None,
        detection_threshold: float | None = None,
    ):
        models_dir = settings.ai_models_path
        self.detection_model_path = Path(
            detection_model_path or models_dir / YUNET_MODEL_FILENAME
        )
        self.recognition_model_path = Path(
            recognition_model_path or models_dir / SFACE_MODEL_FILENAME
        )
        self.target_fps = (
            target_fps if target_fps is not None else settings.AI_TARGET_FPS
        )
        self.detection_threshold = (
            detection_threshold
            if detection_threshold is not None
            else settings.AI_DETECTION_THRESHOLD
        )
        self._lock = Lock()
        self._detector = None
        self._recognizer = None

    def missing_models(self) -> list[str]:
        missing: list[str] = []
        if not self.detection_model_path.is_file():
            missing.append(str(self.detection_model_path))
        if not self.recognition_model_path.is_file():
            missing.append(str(self.recognition_model_path))
        return missing

    def _load_models(self) -> None:
        missing = self.missing_models()
        if missing:
            raise AIModelsUnavailableError(
                "Required AI model files are missing: " + ", ".join(missing)
            )
        if self._detector is None:
            try:
                self._detector = cv2.FaceDetectorYN.create(
                    str(self.detection_model_path),
                    "",
                    (320, 320),
                    self.detection_threshold,
                    0.3,
                    5000,
                )
            except cv2.error as exc:
                raise AIModelsUnavailableError(
                    "Failed to load the YuNet detection model"
                ) from exc
        if self._recognizer is None:
            try:
                self._recognizer = cv2.FaceRecognizerSF.create(
                    str(self.recognition_model_path),
                    "",
                )
            except cv2.error as exc:
                raise AIModelsUnavailableError(
                    "Failed to load the SFace recognition model"
                ) from exc

    def load_models(self) -> None:
        with self._lock:
            self._load_models()

    @property
    def detector(self):
        if self._detector is None:
            self._load_models()
        return self._detector

    @property
    def recognizer(self):
        if self._recognizer is None:
            self._load_models()
        return self._recognizer

    def process_frame(self, frame) -> dict:
        detector = self.detector
        recognizer = self.recognizer

        height, width = frame.shape[:2]
        detector.setInputSize((width, height))

        start = time.perf_counter()
        _, faces = detector.detect(frame)
        detection_time = time.perf_counter() - start

        face_count = 0 if faces is None else len(faces)

        valid_embeddings = 0
        failed_embeddings = 0
        recognition_time = 0.0

        result = frame.copy()

        if faces is not None:
            for face in faces:
                x, y, w, h = face[:4].astype(int)

                start = time.perf_counter()
                try:
                    aligned_face = recognizer.alignCrop(frame, face)
                    embedding = recognizer.feature(aligned_face)
                    if embedding.size == 128:
                        valid_embeddings += 1
                    else:
                        failed_embeddings += 1
                except cv2.error:
                    failed_embeddings += 1
                recognition_time += time.perf_counter() - start

                cv2.rectangle(result, (x, y), (x + w, y + h), (0, 255, 0), 2)

        return {
            "face_count": face_count,
            "valid_embeddings": valid_embeddings,
            "failed_embeddings": failed_embeddings,
            "detection_time": detection_time,
            "recognition_time": recognition_time,
        }

    def process_video(self, video_path: Path | str) -> dict:
        with self._lock:
            self._load_models()
            return self._process_video_locked(Path(video_path))

    def _process_video_locked(self, video_path: Path) -> dict:
        cap = cv2.VideoCapture(str(video_path))
        if not cap.isOpened():
            cap.release()
            raise IOError("Unable to open video")

        fps = cap.get(cv2.CAP_PROP_FPS)
        if not math.isfinite(fps) or fps <= 0:
            cap.release()
            raise ValueError("Invalid FPS")

        total_frames = int(cap.get(cv2.CAP_PROP_FRAME_COUNT))
        frame_interval = max(1, round(fps / self.target_fps))

        logger.info(
            "ai_video_started video=%s fps=%.2f frames=%s interval=%s",
            video_path.name,
            fps,
            total_frames,
            frame_interval,
        )

        frame_index = 0
        processed_frames = 0

        total_faces = 0
        total_embeddings = 0
        total_failures = 0

        total_detection_time = 0.0
        total_recognition_time = 0.0

        frame_results: list[dict] = []

        start = time.perf_counter()

        try:
            while True:
                ret, frame = cap.read()
                if not ret:
                    break

                if frame_index % frame_interval == 0:
                    result = self.process_frame(frame)

                    processed_frames += 1
                    total_faces += result["face_count"]
                    total_embeddings += result["valid_embeddings"]
                    total_failures += result["failed_embeddings"]
                    total_detection_time += result["detection_time"]
                    total_recognition_time += result["recognition_time"]

                    frame_results.append(
                        {
                            "frame_index": frame_index,
                            "timestamp": round(frame_index / fps, 3),
                            **result,
                        }
                    )

                    logger.debug(
                        "ai_video_frame frame=%06d faces=%d valid_embeddings=%d",
                        frame_index,
                        result["face_count"],
                        result["valid_embeddings"],
                    )

                frame_index += 1
        finally:
            cap.release()

        elapsed = time.perf_counter() - start

        report = {
            "video": video_path.name,
            "video_fps": fps,
            "target_fps": self.target_fps,
            "frames_read": frame_index,
            "frames_processed": processed_frames,
            "total_face_detections": total_faces,
            "valid_embeddings": total_embeddings,
            "failed_embeddings": total_failures,
            "detection_time_seconds": round(total_detection_time, 3),
            "recognition_time_seconds": round(total_recognition_time, 3),
            "total_processing_time_seconds": round(elapsed, 3),
            "frames": frame_results,
        }

        if total_faces > 0:
            report["extraction_success_rate"] = round(
                total_embeddings / total_faces * 100, 2
            )

        logger.info(
            "ai_video_finished video=%s frames_processed=%d faces=%d duration=%.3fs",
            video_path.name,
            processed_frames,
            total_faces,
            elapsed,
        )
        return report

    @staticmethod
    def save_report(report: dict, output_path: Path | str) -> Path:
        target = Path(output_path)
        target.parent.mkdir(parents=True, exist_ok=True)
        with open(target, "w", encoding="utf-8") as file:
            json.dump(report, file, indent=4, ensure_ascii=False)
        return target
