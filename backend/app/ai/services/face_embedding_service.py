from pathlib import Path

import cv2

from app.ai.services.video_pipeline import VideoPipeline
from app.core.config import settings


class FaceEmbeddingService:
    """Single-face embedding extraction and cosine comparison (SFace)."""

    def __init__(
        self,
        pipeline: VideoPipeline | None = None,
        *,
        max_size: int = 480,
        fallback_detection_threshold: float = 0.6,
        recognition_threshold: float | None = None,
    ):
        self.pipeline = pipeline or VideoPipeline()
        self.max_size = max_size
        self.fallback_detection_threshold = fallback_detection_threshold
        self.recognition_threshold = (
            recognition_threshold
            if recognition_threshold is not None
            else settings.AI_RECOGNITION_THRESHOLD
        )

    def resize_image(self, image):
        height, width = image.shape[:2]
        if max(height, width) > self.max_size:
            scale = self.max_size / max(height, width)
            new_width = max(1, int(width * scale))
            new_height = max(1, int(height * scale))
            image = cv2.resize(
                image,
                (new_width, new_height),
                interpolation=cv2.INTER_AREA,
            )
        return image

    def extract_embedding(self, image_path, *, aligned_output_dir=None):
        image_path = Path(image_path)
        image = cv2.imread(str(image_path))
        if image is None:
            raise FileNotFoundError(f"Unable to load image: {image_path}")

        image = self.resize_image(image)
        height, width = image.shape[:2]

        detector = self.pipeline.detector
        recognizer = self.pipeline.recognizer

        detector.setInputSize((width, height))
        detector.setScoreThreshold(self.pipeline.detection_threshold)
        _, faces = detector.detect(image)

        if faces is None or len(faces) == 0:
            detector.setScoreThreshold(self.fallback_detection_threshold)
            _, faces = detector.detect(image)

        face_count = 0 if faces is None else len(faces)
        if face_count == 0:
            raise ValueError(f"No face detected in {image_path}")
        if face_count > 1:
            raise ValueError(f"Multiple faces detected in {image_path}")

        face = faces[0]
        aligned_face = recognizer.alignCrop(image, face)
        embedding = recognizer.feature(aligned_face).copy()

        if aligned_output_dir is not None:
            output_dir = Path(aligned_output_dir)
            output_dir.mkdir(parents=True, exist_ok=True)
            output_path = output_dir / f"{image_path.stem}_aligned.jpg"
            if not cv2.imwrite(str(output_path), aligned_face):
                raise IOError(f"Unable to save aligned face: {output_path}")

        return embedding

    def compare_faces(self, embedding1, embedding2) -> float:
        score = self.pipeline.recognizer.match(
            embedding1,
            embedding2,
            cv2.FaceRecognizerSF_FR_COSINE,
        )
        return float(score)
