import asyncio
import io
from pathlib import Path

import numpy as np
import pytest
from fastapi import UploadFile

import app.ai.services.video_pipeline as pipeline_module
from app.ai.services.face_embedding_service import FaceEmbeddingService
from app.ai.services.video_analysis_service import (
    VideoAnalysisService,
    get_video_analysis_service,
)
from app.ai.services.video_pipeline import AIModelsUnavailableError, VideoPipeline
from app.core.config import settings
from app.main import app
from app.utils.exceptions import (
    AIServiceUnavailableError,
    BadRequestError,
    PayloadTooLargeError,
    UnprocessableEntityError,
    UnsupportedMediaTypeError,
)
from tests.conftest import API


def report_dict(*, frames_processed: int = 2) -> dict:
    frames = [
        {
            "frame_index": 0,
            "timestamp": 0.0,
            "face_count": 2,
            "valid_embeddings": 2,
            "failed_embeddings": 0,
            "detection_time": 0.01,
            "recognition_time": 0.02,
        }
    ]
    return {
        "video": "video.mp4",
        "video_fps": 25.0,
        "target_fps": 2,
        "frames_read": 50,
        "frames_processed": frames_processed,
        "total_face_detections": 2 if frames_processed else 0,
        "valid_embeddings": 2 if frames_processed else 0,
        "failed_embeddings": 0,
        "detection_time_seconds": 0.01,
        "recognition_time_seconds": 0.02,
        "total_processing_time_seconds": 0.03,
        "extraction_success_rate": 100.0 if frames_processed else None,
        "frames": frames if frames_processed else [],
    }


class FakePipeline:
    def __init__(self, *, report: dict | None = None, error: Exception | None = None):
        self.report = report
        self.error = error
        self.calls = 0

    def process_video(self, video_path: Path) -> dict:
        self.calls += 1
        assert video_path.is_file()
        if self.error is not None:
            raise self.error
        return self.report


def make_upload(filename: str = "lesson.mp4", content: bytes = b"video-bytes"):
    return UploadFile(file=io.BytesIO(content), filename=filename)


@pytest.fixture
def override_ai_service():
    def _override(service: VideoAnalysisService) -> None:
        app.dependency_overrides[get_video_analysis_service] = lambda: service

    yield _override
    app.dependency_overrides.pop(get_video_analysis_service, None)


def test_video_pipeline_reports_missing_models(tmp_path):
    pipeline = VideoPipeline(
        detection_model_path=tmp_path / "missing_yunet.onnx",
        recognition_model_path=tmp_path / "missing_sface.onnx",
    )
    assert len(pipeline.missing_models()) == 2
    with pytest.raises(AIModelsUnavailableError):
        pipeline.load_models()


def test_video_pipeline_loads_and_caches_models(tmp_path, monkeypatch):
    yunet = tmp_path / "yunet.onnx"
    sface = tmp_path / "sface.onnx"
    yunet.write_bytes(b"model")
    sface.write_bytes(b"model")
    calls = {"detector": 0, "recognizer": 0}

    class FakeDetector:
        @staticmethod
        def create(path, config, size, threshold, nms, top_k):
            calls["detector"] += 1
            assert path == str(yunet)
            assert threshold == 0.8
            return object()

    class FakeRecognizer:
        @staticmethod
        def create(path, config):
            calls["recognizer"] += 1
            assert path == str(sface)
            return object()

    monkeypatch.setattr(pipeline_module.cv2, "FaceDetectorYN", FakeDetector)
    monkeypatch.setattr(pipeline_module.cv2, "FaceRecognizerSF", FakeRecognizer)

    pipeline = VideoPipeline(
        detection_model_path=yunet,
        recognition_model_path=sface,
    )
    pipeline.load_models()
    pipeline.load_models()
    assert pipeline.detector is not None
    assert pipeline.recognizer is not None
    assert calls == {"detector": 1, "recognizer": 1}


def test_real_models_load_if_installed():
    pipeline = VideoPipeline()
    if pipeline.missing_models():
        pytest.skip("ONNX model weights are not installed")
    pipeline.load_models()
    assert pipeline.detector is not None
    assert pipeline.recognizer is not None


def test_face_embedding_service_resize_and_compare():
    class FakeRecognizer:
        def match(self, embedding1, embedding2, metric):
            return 0.75

    class FakePipeline:
        recognizer = FakeRecognizer()
        detection_threshold = 0.8

    service = FaceEmbeddingService(
        pipeline=FakePipeline(),
        max_size=480,
        recognition_threshold=0.363,
    )
    image = np.zeros((960, 480, 3), dtype=np.uint8)
    resized = service.resize_image(image)
    assert resized.shape[:2] == (480, 240)
    assert service.compare_faces("a", "b") == 0.75


def test_video_analysis_service_success():
    pipeline = FakePipeline(report=report_dict())
    response = asyncio.run(VideoAnalysisService(pipeline).analyze_upload(make_upload()))
    assert response.status == "success"
    assert response.analysis.frames_processed == 2
    assert response.analysis.frames[0].face_count == 2
    assert pipeline.calls == 1


def test_video_analysis_service_rejects_invalid_inputs():
    service = VideoAnalysisService(FakePipeline(report=report_dict()))
    with pytest.raises(UnsupportedMediaTypeError):
        asyncio.run(service.analyze_upload(make_upload(filename="lesson.avi")))
    with pytest.raises(BadRequestError):
        asyncio.run(service.analyze_upload(make_upload(content=b"")))


def test_video_analysis_service_rejects_oversized_video(monkeypatch):
    monkeypatch.setattr(settings, "AI_VIDEO_MAX_SIZE", 4)
    service = VideoAnalysisService(FakePipeline(report=report_dict()))
    with pytest.raises(PayloadTooLargeError):
        asyncio.run(service.analyze_upload(make_upload(content=b"too-large")))


def test_video_analysis_service_maps_pipeline_errors():
    with pytest.raises(AIServiceUnavailableError):
        asyncio.run(
            VideoAnalysisService(
                FakePipeline(error=AIModelsUnavailableError("missing"))
            ).analyze_upload(make_upload())
        )
    with pytest.raises(UnprocessableEntityError):
        asyncio.run(
            VideoAnalysisService(
                FakePipeline(error=ValueError("bad video"))
            ).analyze_upload(make_upload())
        )
    with pytest.raises(UnprocessableEntityError):
        asyncio.run(
            VideoAnalysisService(
                FakePipeline(report=report_dict(frames_processed=0))
            ).analyze_upload(make_upload())
        )


def test_analyze_video_requires_professor(
    client, admin_headers, student_headers, override_ai_service
):
    override_ai_service(
        VideoAnalysisService(FakePipeline(report=report_dict()))
    )
    files = {"file": ("lesson.mp4", b"video-bytes", "video/mp4")}

    assert client.post(f"{API}/ai/analyze-video", files=files).status_code == 401
    assert (
        client.post(
            f"{API}/ai/analyze-video", headers=admin_headers, files=files
        ).status_code
        == 403
    )
    assert (
        client.post(
            f"{API}/ai/analyze-video", headers=student_headers, files=files
        ).status_code
        == 403
    )


def test_professor_can_analyze_video(
    client, professor_headers, override_ai_service
):
    pipeline = FakePipeline(report=report_dict())
    override_ai_service(VideoAnalysisService(pipeline))

    response = client.post(
        f"{API}/ai/analyze-video",
        headers=professor_headers,
        files={"file": ("lesson.mp4", b"video-bytes", "video/mp4")},
    )
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["status"] == "success"
    assert body["analysis"]["frames_processed"] == 2
    assert pipeline.calls == 1


def test_analyze_video_input_validation(
    client, professor_headers, override_ai_service, monkeypatch
):
    override_ai_service(
        VideoAnalysisService(FakePipeline(report=report_dict()))
    )

    wrong_type = client.post(
        f"{API}/ai/analyze-video",
        headers=professor_headers,
        files={"file": ("lesson.avi", b"video-bytes", "video/avi")},
    )
    assert wrong_type.status_code == 415

    empty = client.post(
        f"{API}/ai/analyze-video",
        headers=professor_headers,
        files={"file": ("lesson.mp4", b"", "video/mp4")},
    )
    assert empty.status_code == 400

    monkeypatch.setattr(settings, "AI_VIDEO_MAX_SIZE", 4)
    oversized = client.post(
        f"{API}/ai/analyze-video",
        headers=professor_headers,
        files={"file": ("lesson.mp4", b"too-large-video", "video/mp4")},
    )
    assert oversized.status_code == 413


def test_analyze_video_returns_503_when_models_missing(
    client, professor_headers, tmp_path, override_ai_service
):
    pipeline = VideoPipeline(
        detection_model_path=tmp_path / "missing_yunet.onnx",
        recognition_model_path=tmp_path / "missing_sface.onnx",
    )
    override_ai_service(VideoAnalysisService(pipeline))

    response = client.post(
        f"{API}/ai/analyze-video",
        headers=professor_headers,
        files={"file": ("lesson.mp4", b"video-bytes", "video/mp4")},
    )
    assert response.status_code == 503
    assert response.json()["detail"] == "AI models are not available"


def test_analyze_video_returns_422_for_unprocessable_video(
    client, professor_headers, override_ai_service
):
    override_ai_service(
        VideoAnalysisService(FakePipeline(error=ValueError("broken video")))
    )
    response = client.post(
        f"{API}/ai/analyze-video",
        headers=professor_headers,
        files={"file": ("lesson.mp4", b"video-bytes", "video/mp4")},
    )
    assert response.status_code == 422
    assert response.json()["detail"] == "Unable to process this video"

    override_ai_service(
        VideoAnalysisService(
            FakePipeline(report=report_dict(frames_processed=0))
        )
    )
    empty_frames = client.post(
        f"{API}/ai/analyze-video",
        headers=professor_headers,
        files={"file": ("lesson.mp4", b"video-bytes", "video/mp4")},
    )
    assert empty_frames.status_code == 422
    assert empty_frames.json()["detail"] == "No usable frames found in the video"


def test_analyze_video_in_openapi(client):
    schema = client.get("/openapi.json").json()
    assert "/api/v1/ai/analyze-video" in schema["paths"]
