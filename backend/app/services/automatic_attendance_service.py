import logging
from dataclasses import dataclass

import cv2
from fastapi import Depends, UploadFile
from sqlalchemy.orm import Session
from starlette.concurrency import run_in_threadpool

from app.ai.schemas.attendance_recognition import (
    AttendanceAnalysisResult,
    AttendanceStudentResult,
    ManualVerificationResult,
    UnknownFaceResult,
)
from app.ai.schemas.video_analysis import VideoAnalysisReport, VideoAnalysisResponse
from app.ai.services.face_matching_service import (
    FaceMatchingService,
    RecognitionAnalysis,
    get_face_matching_service,
)
from app.ai.services.video_pipeline import AIModelsUnavailableError
from app.ai.services.video_upload import stored_video_upload
from app.database.connection import get_db
from app.dependencies.authorization import get_current_professor
from app.models.attendance import AttendanceSession
from app.models.professor import Professor
from app.models.student import Student
from app.repositories.student_repository import StudentRepository
from app.services.attendance_service import AttendanceService
from app.utils.exceptions import (
    AIServiceUnavailableError,
    AppError,
    UnprocessableEntityError,
)
from app.utils.files import resolve_document
from app.utils.video_compression import compress_and_store_session_video

logger = logging.getLogger("app.ai.automatic_attendance")


@dataclass
class _ManualVerificationInfo:
    reason: str
    similarity_score: float | None = None
    detected_at: float | None = None


class AutomaticAttendanceService:
    """Connects existing face detection to student photos and attendance records."""

    def __init__(
        self,
        db: Session,
        professor: Professor,
        face_service: FaceMatchingService | None = None,
    ):
        self.db = db
        self.professor = professor
        self.attendance = AttendanceService(db)
        self.students = StudentRepository(db)
        self.face_service = face_service or FaceMatchingService()

    def _extract_references(
        self, roster: list[Student]
    ) -> tuple[dict[int, object], dict[int, str]]:
        references: dict[int, object] = {}
        issues: dict[int, str] = {}

        for student in roster:
            photo_path = student.user.photo_path if student.user is not None else None
            if not photo_path:
                issues[student.id] = "reference_photo_unavailable"
                continue

            try:
                path = resolve_document(photo_path)
                if not path.is_file():
                    raise FileNotFoundError(str(path))
                references[student.id] = self.face_service.extract_embedding(path)
            except AIModelsUnavailableError:
                raise
            except (OSError, ValueError, cv2.error, AppError):
                logger.warning("ai_reference_photo_failed student_id=%s", student.id)
                issues[student.id] = "reference_photo_unavailable"

        return references, issues

    def _apply_attendance(
        self,
        session: AttendanceSession,
        roster: list[Student],
        recognition: RecognitionAnalysis,
        reference_issues: dict[int, str],
    ) -> AttendanceAnalysisResult:
        roster_by_id = {student.id: student for student in roster}
        present_payload = {
            student_id: (match.similarity_score, match.timestamp)
            for student_id, match in recognition.matches.items()
            if student_id in roster_by_id
        }

        manual_info: dict[int, _ManualVerificationInfo] = {
            student_id: _ManualVerificationInfo(reason=reason)
            for student_id, reason in reference_issues.items()
            if student_id in roster_by_id
        }

        for ambiguous in recognition.ambiguous_faces:
            for student_id, score in ambiguous.candidates:
                if student_id not in roster_by_id or student_id in present_payload:
                    continue
                existing = manual_info.get(student_id)
                if existing is None:
                    manual_info[student_id] = _ManualVerificationInfo(
                        reason="ambiguous_match",
                        similarity_score=score,
                        detected_at=ambiguous.timestamp,
                    )
                elif (
                    existing.similarity_score is None
                    or score > existing.similarity_score
                ):
                    existing.similarity_score = score
                    existing.detected_at = ambiguous.timestamp

        manual_info = {
            student_id: info
            for student_id, info in manual_info.items()
            if student_id not in present_payload
        }
        manual_ids = set(manual_info)
        absent_ids = {
            student.id
            for student in roster
            if student.id not in present_payload and student.id not in manual_ids
        }

        outcome = self.attendance.record_automatic_attendance(
            self.professor,
            session,
            present=present_payload,
            absent_student_ids=absent_ids,
            manual_student_ids=manual_ids,
        )

        present_results: list[AttendanceStudentResult] = []
        absent_results: list[AttendanceStudentResult] = []
        manual_results: list[ManualVerificationResult] = []

        for student in roster:
            student_name = student.user.full_name if student.user is not None else ""
            if student.id in present_payload:
                similarity_score, detected_at = present_payload[student.id]
                record = outcome.records.get(student.id)
                present_results.append(
                    AttendanceStudentResult(
                        student_id=student.id,
                        student_number=student.student_number,
                        student_name=student_name,
                        similarity_score=round(similarity_score, 4),
                        detected_at=round(detected_at, 3),
                        attendance_record_id=record.id if record is not None else None,
                        attendance_status=record.status if record is not None else None,
                        already_recorded=student.id in outcome.existing_student_ids,
                    )
                )
            elif student.id in absent_ids:
                record = outcome.records.get(student.id)
                absent_results.append(
                    AttendanceStudentResult(
                        student_id=student.id,
                        student_number=student.student_number,
                        student_name=student_name,
                        attendance_record_id=record.id if record is not None else None,
                        attendance_status=record.status if record is not None else None,
                        already_recorded=student.id in outcome.existing_student_ids,
                    )
                )

            info = manual_info.get(student.id)
            if info is not None:
                manual_results.append(
                    ManualVerificationResult(
                        student_id=student.id,
                        student_number=student.student_number,
                        student_name=student_name,
                        similarity_score=(
                            round(info.similarity_score, 4)
                            if info.similarity_score is not None
                            else None
                        ),
                        detected_at=(
                            round(info.detected_at, 3)
                            if info.detected_at is not None
                            else None
                        ),
                        reason=info.reason,
                    )
                )

        unknown_results = [
            UnknownFaceResult(
                frame_index=unknown.frame_index,
                timestamp=unknown.timestamp,
                best_similarity_score=unknown.best_similarity_score,
            )
            for unknown in recognition.unknown_faces
        ]

        return AttendanceAnalysisResult(
            session_id=session.id,
            course_id=session.course_id,
            course_code=session.course_code,
            present=present_results,
            absent=absent_results,
            unknown_faces=unknown_results,
            manual_verification=manual_results,
        )

    async def analyze_upload(
        self, upload: UploadFile, session_id: int
    ) -> VideoAnalysisResponse:
        session = self.attendance.session_for_face_detection(
            self.professor, session_id
        )
        roster = self.students.list_by_course(session.course_id)

        async with stored_video_upload(upload) as video_path:
            try:
                references, reference_issues = await run_in_threadpool(
                    self._extract_references, roster
                )
            except AIModelsUnavailableError as exc:
                logger.warning("ai_models_unavailable: %s", exc)
                raise AIServiceUnavailableError("AI models are not available") from exc

            try:
                recognition = await run_in_threadpool(
                    self.face_service.analyze_video, video_path, references
                )
            except AIModelsUnavailableError as exc:
                logger.warning("ai_models_unavailable: %s", exc)
                raise AIServiceUnavailableError("AI models are not available") from exc
            except (OSError, ValueError, cv2.error) as exc:
                logger.warning("ai_video_processing_failed: %s", exc)
                raise UnprocessableEntityError("Unable to process this video") from exc

            if recognition.report.get("frames_processed", 0) == 0:
                raise UnprocessableEntityError("No usable frames found in the video")

            attendance_result = self._apply_attendance(
                session, roster, recognition, reference_issues
            )

            try:
                rel_path = await run_in_threadpool(
                    compress_and_store_session_video, video_path, session.id
                )
                session.video_path = rel_path
                self.db.add(session)
                self.db.commit()
                self.db.refresh(session)
            except OSError:
                logger.warning("session_video_store_failed session_id=%s", session.id)

        return VideoAnalysisResponse(
            status="success",
            analysis=VideoAnalysisReport(**recognition.report),
            attendance=attendance_result,
        )


def get_automatic_attendance_service(
    professor: Professor = Depends(get_current_professor),
    db: Session = Depends(get_db),
    face_service: FaceMatchingService = Depends(get_face_matching_service),
) -> AutomaticAttendanceService:
    return AutomaticAttendanceService(db, professor, face_service)
