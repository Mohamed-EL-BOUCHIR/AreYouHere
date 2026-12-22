import logging
import math
import time
from dataclasses import dataclass, field
from pathlib import Path
from threading import Lock

import cv2
import numpy as np

from app.ai.services.face_embedding_service import FaceEmbeddingService
from app.ai.services.video_pipeline import VideoPipeline
from app.core.config import settings

logger = logging.getLogger("app.ai.face_matching")


@dataclass
class FaceMatch:
    student_id: int
    similarity_score: float
    frame_index: int
    timestamp: float
    detections: int = 1


@dataclass
class UnknownFace:
    frame_index: int
    timestamp: float
    best_similarity_score: float | None = None


@dataclass
class AmbiguousFace:
    candidates: list[tuple[int, float]]
    frame_index: int
    timestamp: float


@dataclass
class RecognitionAnalysis:
    report: dict
    matches: dict[int, FaceMatch] = field(default_factory=dict)
    unknown_faces: list[UnknownFace] = field(default_factory=list)
    ambiguous_faces: list[AmbiguousFace] = field(default_factory=list)


class FaceMatchingService:
    """Matches detected faces against student reference embeddings.

    Reuses the existing YuNet detector and SFace recognizer exposed by
    ``VideoPipeline``. The detection model and algorithm are unchanged.
    """

    def __init__(
        self,
        pipeline: VideoPipeline | None = None,
        *,
        recognition_threshold: float | None = None,
        ambiguity_margin: float | None = None,
    ):
        self.pipeline = pipeline or VideoPipeline()
        self.embedding_service = FaceEmbeddingService(
            pipeline=self.pipeline,
            recognition_threshold=recognition_threshold,
        )
        self.recognition_threshold = self.embedding_service.recognition_threshold
        self.ambiguity_margin = (
            ambiguity_margin
            if ambiguity_margin is not None
            else settings.AI_RECOGNITION_MARGIN
        )
        self._lock = Lock()

    def extract_embedding(self, image_path: Path | str) -> np.ndarray:
        return self.embedding_service.extract_embedding(image_path)

    def classify_embedding(
        self,
        embedding,
        references: dict[int, np.ndarray],
    ) -> tuple[int | None, list[tuple[int, float]], float | None]:
        if not references:
            return None, [], None

        scores = [
            (student_id, float(self.embedding_service.compare_faces(embedding, reference)))
            for student_id, reference in references.items()
        ]
        scores.sort(key=lambda item: item[1], reverse=True)
        best_student_id, best_score = scores[0]

        if best_score < self.recognition_threshold:
            return None, [], best_score

        if len(scores) > 1 and (best_score - scores[1][1]) < self.ambiguity_margin:
            return None, scores[:2], best_score

        return best_student_id, [], best_score

    def analyze_video(
        self,
        video_path: Path | str,
        references: dict[int, np.ndarray],
    ) -> RecognitionAnalysis:
        with self._lock:
            return self._analyze_video_locked(Path(video_path), references)

    def _analyze_video_locked(
        self,
        video_path: Path,
        references: dict[int, np.ndarray],
    ) -> RecognitionAnalysis:
        self.pipeline.load_models()
        detector = self.pipeline.detector
        recognizer = self.pipeline.recognizer

        cap = cv2.VideoCapture(str(video_path))
        if not cap.isOpened():
            cap.release()
            raise IOError("Unable to open video")

        fps = cap.get(cv2.CAP_PROP_FPS)
        if not math.isfinite(fps) or fps <= 0:
            cap.release()
            raise ValueError("Invalid FPS")

        total_frames = int(cap.get(cv2.CAP_PROP_FRAME_COUNT))
        target_fps = self.pipeline.target_fps
        frame_interval = max(1, round(fps / target_fps))
        detector.setScoreThreshold(self.pipeline.detection_threshold)

        logger.info(
            "ai_matching_started video=%s fps=%.2f frames=%s references=%d",
            video_path.name,
            fps,
            total_frames,
            len(references),
        )

        frame_index = 0
        processed_frames = 0
        total_faces = 0
        total_embeddings = 0
        total_failures = 0
        total_detection_time = 0.0
        total_recognition_time = 0.0
        frame_results: list[dict] = []
        matches: dict[int, FaceMatch] = {}
        unknown_faces: list[UnknownFace] = []
        ambiguous_faces: list[AmbiguousFace] = []

        start = time.perf_counter()

        try:
            while True:
                ret, frame = cap.read()
                if not ret:
                    break

                if frame_index % frame_interval == 0:
                    height, width = frame.shape[:2]
                    detector.setInputSize((width, height))

                    detection_start = time.perf_counter()
                    _, faces = detector.detect(frame)
                    detection_time = time.perf_counter() - detection_start

                    face_count = 0 if faces is None else len(faces)
                    valid_embeddings = 0
                    failed_embeddings = 0
                    recognition_time = 0.0
                    timestamp = round(frame_index / fps, 3)

                    if faces is not None:
                        for face in faces:
                            recognition_start = time.perf_counter()
                            try:
                                aligned_face = recognizer.alignCrop(frame, face)
                                embedding = recognizer.feature(aligned_face)
                            except cv2.error:
                                failed_embeddings += 1
                                recognition_time += time.perf_counter() - recognition_start
                                continue
                            recognition_time += time.perf_counter() - recognition_start

                            if embedding.size != 128:
                                failed_embeddings += 1
                                continue

                            valid_embeddings += 1
                            matched_id, candidates, best_score = self.classify_embedding(
                                embedding, references
                            )

                            if candidates:
                                ambiguous_faces.append(
                                    AmbiguousFace(
                                        candidates=candidates,
                                        frame_index=frame_index,
                                        timestamp=timestamp,
                                    )
                                )
                                continue

                            if matched_id is not None:
                                existing = matches.get(matched_id)
                                if existing is None:
                                    matches[matched_id] = FaceMatch(
                                        student_id=matched_id,
                                        similarity_score=best_score,
                                        frame_index=frame_index,
                                        timestamp=timestamp,
                                    )
                                else:
                                    existing.detections += 1
                                    if best_score > existing.similarity_score:
                                        existing.similarity_score = best_score
                                        existing.frame_index = frame_index
                                        existing.timestamp = timestamp
                                continue

                            unknown_faces.append(
                                UnknownFace(
                                    frame_index=frame_index,
                                    timestamp=timestamp,
                                    best_similarity_score=(
                                        round(best_score, 4)
                                        if best_score is not None
                                        else None
                                    ),
                                )
                            )

                    processed_frames += 1
                    total_faces += face_count
                    total_embeddings += valid_embeddings
                    total_failures += failed_embeddings
                    total_detection_time += detection_time
                    total_recognition_time += recognition_time

                    frame_results.append(
                        {
                            "frame_index": frame_index,
                            "timestamp": timestamp,
                            "face_count": face_count,
                            "valid_embeddings": valid_embeddings,
                            "failed_embeddings": failed_embeddings,
                            "detection_time": detection_time,
                            "recognition_time": recognition_time,
                        }
                    )

                frame_index += 1
        finally:
            cap.release()

        elapsed = time.perf_counter() - start

        report = {
            "video": video_path.name,
            "video_fps": fps,
            "target_fps": target_fps,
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
            "ai_matching_finished video=%s frames_processed=%d faces=%d matches=%d "
            "unknown=%d ambiguous=%d duration=%.3fs",
            video_path.name,
            processed_frames,
            total_faces,
            len(matches),
            len(unknown_faces),
            len(ambiguous_faces),
            elapsed,
        )
        return RecognitionAnalysis(
            report=report,
            matches=matches,
            unknown_faces=unknown_faces,
            ambiguous_faces=ambiguous_faces,
        )


def get_face_matching_service() -> FaceMatchingService:
    return FaceMatchingService()
