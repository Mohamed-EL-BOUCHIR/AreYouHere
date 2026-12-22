from pathlib import Path

import numpy as np
import pytest
from sqlalchemy import select

import app.ai.services.face_matching_service as face_matching_module
from app.ai.services.face_matching_service import (
    AmbiguousFace,
    FaceMatch,
    FaceMatchingService,
    RecognitionAnalysis,
    UnknownFace,
    get_face_matching_service,
)
from app.core.config import settings
from app.main import app
from app.models.attendance import AttendanceRecord
from app.models.notification import Notification
from tests.conftest import API


def make_report(*, frames_processed: int = 1) -> dict:
    frames = [
        {
            "frame_index": 0,
            "timestamp": 0.0,
            "face_count": 1,
            "valid_embeddings": 1,
            "failed_embeddings": 0,
            "detection_time": 0.01,
            "recognition_time": 0.02,
        }
    ]
    return {
        "video": "video.mp4",
        "video_fps": 10.0,
        "target_fps": 2,
        "frames_read": 10,
        "frames_processed": frames_processed,
        "total_face_detections": 1 if frames_processed else 0,
        "valid_embeddings": 1 if frames_processed else 0,
        "failed_embeddings": 0,
        "detection_time_seconds": 0.01,
        "recognition_time_seconds": 0.02,
        "total_processing_time_seconds": 0.03,
        "extraction_success_rate": 100.0 if frames_processed else None,
        "frames": frames if frames_processed else [],
    }


class FakeFaceMatchingService:
    def __init__(
        self,
        *,
        matches: dict[int, FaceMatch] | None = None,
        unknown_faces: list[UnknownFace] | None = None,
        ambiguous_faces: list[AmbiguousFace] | None = None,
        report: dict | None = None,
        error: Exception | None = None,
    ):
        self.matches = matches or {}
        self.unknown_faces = unknown_faces or []
        self.ambiguous_faces = ambiguous_faces or []
        self.report = report or make_report()
        self.error = error
        self.calls = 0
        self.references = None

    def extract_embedding(self, image_path):
        return str(image_path)

    def analyze_video(self, video_path, references):
        self.calls += 1
        self.references = references
        if self.error is not None:
            raise self.error

        matches = {
            student_id: match
            for student_id, match in self.matches.items()
            if student_id in references
        }
        ambiguous_faces = []
        for ambiguous in self.ambiguous_faces:
            candidates = [
                (student_id, score)
                for student_id, score in ambiguous.candidates
                if student_id in references
            ]
            if candidates:
                ambiguous_faces.append(
                    AmbiguousFace(
                        candidates=candidates,
                        frame_index=ambiguous.frame_index,
                        timestamp=ambiguous.timestamp,
                    )
                )
        return RecognitionAnalysis(
            report=self.report,
            matches=matches,
            unknown_faces=list(self.unknown_faces),
            ambiguous_faces=ambiguous_faces,
        )


class FakeVideoCapture:
    def __init__(self, frames):
        self.frames = iter(frames)

    def isOpened(self):
        return True

    def get(self, prop):
        return 10.0 if prop == face_matching_module.cv2.CAP_PROP_FPS else 4

    def read(self):
        try:
            return True, next(self.frames)
        except StopIteration:
            return False, None

    def release(self):
        return None


class FakeDetector:
    def __init__(self):
        self.faces = None

    def setInputSize(self, size):
        return None

    def setScoreThreshold(self, threshold):
        return None

    def detect(self, frame):
        face_value = float(frame[0, 0, 0])
        self.faces = [face_value]
        return 1, self.faces


class FakeRecognizer:
    def alignCrop(self, frame, face):
        return face

    def feature(self, aligned_face):
        return np.full((1, 128), float(aligned_face), dtype=np.float32)

    def match(self, embedding1, embedding2, metric):
        first = float(embedding1[0, 0])
        second = float(embedding2[0, 0])
        if first == second:
            return 0.9
        if first == 4.0:
            if second == 1.0:
                return 0.80
            if second == 2.0:
                return 0.78
        return 0.1


class FakePipeline:
    target_fps = 10
    detection_threshold = 0.8

    def __init__(self):
        self.detector = FakeDetector()
        self.recognizer = FakeRecognizer()

    def load_models(self):
        return None


@pytest.fixture
def override_face_service():
    def _override(service) -> None:
        app.dependency_overrides[get_face_matching_service] = lambda: service

    yield _override
    app.dependency_overrides.pop(get_face_matching_service, None)


def attach_photo(db, student, filename: str) -> str:
    relative_path = f"users/students/{filename}"
    path = settings.upload_path / relative_path
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(b"\xff\xd8\xff\xe0fake\xff\xd9")
    student.user.photo_path = relative_path
    db.commit()
    return relative_path


def create_session(client, headers, course_id: int, *, start_time: str = "09:00:00"):
    response = client.post(
        f"{API}/attendance/sessions",
        headers=headers,
        json={
            "course_id": course_id,
            "session_date": "2026-05-01",
            "start_time": start_time,
        },
    )
    assert response.status_code == 201, response.text
    return response.json()


def start_session(client, headers, session_id: int) -> None:
    response = client.post(
        f"{API}/attendance/sessions/{session_id}/start", headers=headers
    )
    assert response.status_code == 200, response.text


def analyze_with_session(client, headers, session_id: int):
    return client.post(
        f"{API}/ai/analyze-video",
        headers=headers,
        data={"session_id": str(session_id)},
        files={"file": ("lesson.mp4", b"video-bytes", "video/mp4")},
    )


def test_face_matching_service_matches_unknown_and_ambiguous(monkeypatch):
    frames = [
        np.full((10, 10, 3), 1, dtype=np.uint8),
        np.full((10, 10, 3), 2, dtype=np.uint8),
        np.full((10, 10, 3), 3, dtype=np.uint8),
        np.full((10, 10, 3), 4, dtype=np.uint8),
    ]
    monkeypatch.setattr(
        face_matching_module.cv2,
        "VideoCapture",
        lambda path: FakeVideoCapture(frames),
    )

    service = FaceMatchingService(
        pipeline=FakePipeline(),
        recognition_threshold=0.363,
        ambiguity_margin=0.05,
    )
    references = {
        1: np.full((1, 128), 1.0, dtype=np.float32),
        2: np.full((1, 128), 2.0, dtype=np.float32),
    }

    result = service.analyze_video(Path("lesson.mp4"), references)

    assert result.report["frames_processed"] == 4
    assert result.report["total_face_detections"] == 4
    assert result.report["valid_embeddings"] == 4
    assert result.report["extraction_success_rate"] == 100.0
    assert set(result.matches) == {1, 2}
    assert result.matches[1].similarity_score == pytest.approx(0.9)
    assert result.matches[1].timestamp == 0.0
    assert result.matches[2].similarity_score == pytest.approx(0.9)
    assert result.matches[2].timestamp == 0.1

    assert len(result.unknown_faces) == 1
    assert result.unknown_faces[0].timestamp == 0.2
    assert result.unknown_faces[0].best_similarity_score == pytest.approx(0.1)

    assert len(result.ambiguous_faces) == 1
    candidates = dict(result.ambiguous_faces[0].candidates)
    assert candidates[1] == pytest.approx(0.80)
    assert candidates[2] == pytest.approx(0.78)
    assert result.ambiguous_faces[0].timestamp == 0.3


def test_analyze_video_with_session_marks_attendance_and_reports_results(
    client,
    db,
    professor_headers,
    course,
    student,
    other_student,
    enrollment,
    other_enrollment,
    override_face_service,
):
    attach_photo(db, student, "student-one.jpg")
    attach_photo(db, other_student, "student-two.jpg")
    session = create_session(client, professor_headers, course.id)
    start_session(client, professor_headers, session["id"])

    face_service = FakeFaceMatchingService(
        matches={
            student.id: FaceMatch(
                student_id=student.id,
                similarity_score=0.91,
                frame_index=4,
                timestamp=1.5,
            )
        },
        unknown_faces=[
            UnknownFace(frame_index=8, timestamp=2.5, best_similarity_score=0.12)
        ],
    )
    override_face_service(face_service)

    response = analyze_with_session(client, professor_headers, session["id"])
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["status"] == "success"
    attendance = body["attendance"]
    assert attendance["session_id"] == session["id"]
    assert attendance["course_id"] == course.id
    assert attendance["course_code"] == course.code

    assert len(attendance["present"]) == 1
    present = attendance["present"][0]
    assert present["student_id"] == student.id
    assert present["student_number"] == student.student_number
    assert present["similarity_score"] == pytest.approx(0.91)
    assert present["detected_at"] == pytest.approx(1.5)
    assert present["attendance_status"] == "PRESENT"
    assert present["already_recorded"] is False
    assert present["attendance_record_id"] is not None

    assert len(attendance["absent"]) == 1
    absent = attendance["absent"][0]
    assert absent["student_id"] == other_student.id
    assert absent["attendance_status"] == "ABSENT"
    assert absent["already_recorded"] is False

    assert attendance["unknown_faces"] == [
        {"frame_index": 8, "timestamp": 2.5, "best_similarity_score": 0.12}
    ]
    assert attendance["manual_verification"] == []

    db.expire_all()
    records = list(
        db.execute(
            select(AttendanceRecord).where(
                AttendanceRecord.session_id == session["id"]
            )
        ).scalars()
    )
    assert len(records) == 2
    by_student = {record.student_id: record for record in records}
    assert by_student[student.id].status.value == "PRESENT"
    assert "AI detected" in by_student[student.id].note
    assert "video_time 1.500s" in by_student[student.id].note
    assert by_student[student.id].marked_at is not None
    assert by_student[other_student.id].status.value == "ABSENT"
    assert by_student[other_student.id].note == "Not detected by AI video analysis"

    notifications = list(
        db.execute(select(Notification)).scalars()
    )
    assert len(notifications) == 2

    second_response = analyze_with_session(client, professor_headers, session["id"])
    assert second_response.status_code == 200, second_response.text
    second_attendance = second_response.json()["attendance"]
    assert second_attendance["present"][0]["already_recorded"] is True
    assert second_attendance["present"][0]["attendance_record_id"] == present[
        "attendance_record_id"
    ]
    assert second_attendance["absent"][0]["already_recorded"] is True
    assert second_attendance["absent"][0]["attendance_record_id"] == absent[
        "attendance_record_id"
    ]

    db.expire_all()
    records_after = list(
        db.execute(
            select(AttendanceRecord).where(
                AttendanceRecord.session_id == session["id"]
            )
        ).scalars()
    )
    assert len(records_after) == 2
    assert len(list(db.execute(select(Notification)).scalars())) == 2


def test_ambiguous_detection_requires_manual_verification(
    client,
    db,
    professor_headers,
    course,
    student,
    other_student,
    enrollment,
    other_enrollment,
    override_face_service,
):
    attach_photo(db, student, "ambiguous-one.jpg")
    attach_photo(db, other_student, "ambiguous-two.jpg")
    session = create_session(client, professor_headers, course.id)
    start_session(client, professor_headers, session["id"])

    face_service = FakeFaceMatchingService(
        ambiguous_faces=[
            AmbiguousFace(
                candidates=[(student.id, 0.80), (other_student.id, 0.78)],
                frame_index=3,
                timestamp=0.75,
            )
        ],
        unknown_faces=[
            UnknownFace(frame_index=5, timestamp=1.25, best_similarity_score=0.15)
        ],
    )
    override_face_service(face_service)

    response = analyze_with_session(client, professor_headers, session["id"])
    assert response.status_code == 200, response.text
    attendance = response.json()["attendance"]
    assert attendance["present"] == []
    assert attendance["absent"] == []
    assert len(attendance["manual_verification"]) == 2
    reasons = {item["student_id"]: item for item in attendance["manual_verification"]}
    assert reasons[student.id]["reason"] == "ambiguous_match"
    assert reasons[student.id]["similarity_score"] == pytest.approx(0.80)
    assert reasons[other_student.id]["similarity_score"] == pytest.approx(0.78)
    assert len(attendance["unknown_faces"]) == 1

    db.expire_all()
    records = db.execute(
        select(AttendanceRecord).where(AttendanceRecord.session_id == session["id"])
    ).scalars().all()
    assert records == []


def test_missing_reference_photo_requires_manual_verification(
    client,
    db,
    professor_headers,
    course,
    student,
    enrollment,
    override_face_service,
):
    session = create_session(client, professor_headers, course.id)
    start_session(client, professor_headers, session["id"])
    face_service = FakeFaceMatchingService(
        unknown_faces=[
            UnknownFace(frame_index=0, timestamp=0.0, best_similarity_score=None)
        ]
    )
    override_face_service(face_service)

    response = analyze_with_session(client, professor_headers, session["id"])
    assert response.status_code == 200, response.text
    attendance = response.json()["attendance"]
    assert attendance["present"] == []
    assert attendance["absent"] == []
    assert len(attendance["manual_verification"]) == 1
    manual = attendance["manual_verification"][0]
    assert manual["student_id"] == student.id
    assert manual["reason"] == "reference_photo_unavailable"
    assert len(attendance["unknown_faces"]) == 1

    db.expire_all()
    records = db.execute(
        select(AttendanceRecord).where(AttendanceRecord.session_id == session["id"])
    ).scalars().all()
    assert records == []


def test_analysis_failure_does_not_mark_attendance(
    client,
    db,
    professor_headers,
    course,
    student,
    enrollment,
    override_face_service,
):
    attach_photo(db, student, "failure-student.jpg")
    session = create_session(client, professor_headers, course.id)
    start_session(client, professor_headers, session["id"])
    face_service = FakeFaceMatchingService(error=ValueError("broken video"))
    override_face_service(face_service)

    response = analyze_with_session(client, professor_headers, session["id"])
    assert response.status_code == 422
    assert face_service.calls == 1

    db.expire_all()
    records = db.execute(
        select(AttendanceRecord).where(AttendanceRecord.session_id == session["id"])
    ).scalars().all()
    assert records == []


def test_analyze_video_with_session_requires_active_owned_session(
    client,
    professor_headers,
    course,
    student,
    enrollment,
    override_face_service,
):
    face_service = FakeFaceMatchingService()
    override_face_service(face_service)

    scheduled = create_session(client, professor_headers, course.id)
    response = analyze_with_session(client, professor_headers, scheduled["id"])
    assert response.status_code == 400
    assert face_service.calls == 0

    start_session(client, professor_headers, scheduled["id"])
    unknown = analyze_with_session(client, professor_headers, 99999)
    assert unknown.status_code == 404
    assert face_service.calls == 0
