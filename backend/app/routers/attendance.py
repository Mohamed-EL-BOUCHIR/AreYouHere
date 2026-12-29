from datetime import date

from fastapi import APIRouter, Depends, Query
from fastapi.responses import FileResponse
from sqlalchemy.orm import Session

from app.database.connection import get_db
from app.dependencies.authorization import get_current_professor, get_current_student
from app.models.attendance import AttendanceRecord
from app.models.enums import AttendanceStatus, SessionStatus
from app.models.professor import Professor
from app.models.student import Student
from app.schemas.attendance import (
    AttendanceMark,
    AttendanceRecordRead,
    AttendanceReport,
    AttendanceUpdate,
    SessionCreate,
    SessionDetail,
    SessionRead,
    StudentAttendanceStats,
)
from app.schemas.common import Page
from app.services.attendance_service import AttendanceService
from app.utils.exceptions import NotFoundError
from app.utils.files import resolve_document
from app.utils.pagination import PageParams

router = APIRouter(prefix="/attendance", tags=["Attendance"])


def _record_page(
    items: list[AttendanceRecord], total: int, page: PageParams
) -> Page[AttendanceRecordRead]:
    return Page[AttendanceRecordRead].create(
        [AttendanceRecordRead.model_validate(item) for item in items],
        total,
        page.page,
        page.size,
    )


@router.post(
    "/sessions",
    response_model=SessionRead,
    status_code=201,
    summary="Create an attendance session",
)
def create_session(
    payload: SessionCreate,
    professor: Professor = Depends(get_current_professor),
    db: Session = Depends(get_db),
) -> object:
    return AttendanceService(db).create_session(professor, payload)


@router.get(
    "/sessions",
    response_model=Page[SessionRead],
    summary="List my attendance sessions",
)
def list_sessions(
    course_id: int | None = Query(default=None),
    session_status: SessionStatus | None = Query(default=None, alias="status"),
    date_from: date | None = Query(default=None),
    date_to: date | None = Query(default=None),
    page: PageParams = Depends(),
    professor: Professor = Depends(get_current_professor),
    db: Session = Depends(get_db),
) -> Page[SessionRead]:
    items, total = AttendanceService(db).list_sessions(
        professor,
        course_id=course_id,
        status=session_status,
        date_from=date_from,
        date_to=date_to,
        offset=page.offset,
        limit=page.limit,
    )
    return Page[SessionRead].create(
        [SessionRead.model_validate(item) for item in items], total, page.page, page.size
    )


@router.get(
    "/sessions/{session_id}",
    response_model=SessionDetail,
    summary="Get an attendance session with records",
)
def get_session(
    session_id: int,
    professor: Professor = Depends(get_current_professor),
    db: Session = Depends(get_db),
) -> object:
    return AttendanceService(db).get_session(professor, session_id)


@router.get(
    "/sessions/{session_id}/video",
    summary="Download/stream the stored compressed video for an attendance session",
    responses={
        401: {"description": "Missing or invalid authentication token"},
        403: {"description": "Professor role required or course not assigned"},
        404: {"description": "Session or video not found"},
    },
)
def get_session_video(
    session_id: int,
    professor: Professor = Depends(get_current_professor),
    db: Session = Depends(get_db),
) -> FileResponse:
    session = AttendanceService(db).get_session(professor, session_id)
    if not session.video_path:
        raise NotFoundError("No video stored for this session")
    path = resolve_document(session.video_path)
    if not path.is_file():
        raise NotFoundError("Session video file not found")
    return FileResponse(
        path=path,
        media_type="video/mp4",
        filename=f"session_{session_id}.mp4",
    )


@router.post(
    "/sessions/{session_id}/start",
    response_model=SessionDetail,
    summary="Start an attendance session",
)
def start_session(
    session_id: int,
    professor: Professor = Depends(get_current_professor),
    db: Session = Depends(get_db),
) -> object:
    return AttendanceService(db).start_session(professor, session_id)


@router.post(
    "/sessions/{session_id}/close",
    response_model=SessionDetail,
    summary="Close an attendance session",
)
def close_session(
    session_id: int,
    professor: Professor = Depends(get_current_professor),
    db: Session = Depends(get_db),
) -> object:
    return AttendanceService(db).close_session(professor, session_id)


@router.post(
    "/sessions/{session_id}/cancel",
    response_model=SessionDetail,
    summary="Cancel an active or scheduled attendance session",
)
def cancel_session(
    session_id: int,
    professor: Professor = Depends(get_current_professor),
    db: Session = Depends(get_db),
) -> object:
    return AttendanceService(db).cancel_session(professor, session_id)


@router.delete(
    "/sessions/{session_id}",
    status_code=204,
    summary="Delete a non-closed attendance session",
)
def delete_session(
    session_id: int,
    professor: Professor = Depends(get_current_professor),
    db: Session = Depends(get_db),
) -> None:
    AttendanceService(db).delete_session(professor, session_id)


@router.post(
    "/sessions/{session_id}/records",
    response_model=AttendanceRecordRead,
    status_code=201,
    summary="Mark a student's attendance",
)
def mark_attendance(
    session_id: int,
    payload: AttendanceMark,
    professor: Professor = Depends(get_current_professor),
    db: Session = Depends(get_db),
) -> AttendanceRecord:
    return AttendanceService(db).mark_attendance(professor, session_id, payload)


@router.patch(
    "/records/{record_id}",
    response_model=AttendanceRecordRead,
    summary="Update an attendance record",
)
def update_record(
    record_id: int,
    payload: AttendanceUpdate,
    professor: Professor = Depends(get_current_professor),
    db: Session = Depends(get_db),
) -> AttendanceRecord:
    return AttendanceService(db).update_record(professor, record_id, payload)


@router.get(
    "/records",
    response_model=Page[AttendanceRecordRead],
    summary="List attendance records for my courses",
)
def list_records(
    course_id: int | None = Query(default=None),
    student_id: int | None = Query(default=None),
    session_id: int | None = Query(default=None),
    record_status: AttendanceStatus | None = Query(default=None, alias="status"),
    date_from: date | None = Query(default=None),
    date_to: date | None = Query(default=None),
    page: PageParams = Depends(),
    professor: Professor = Depends(get_current_professor),
    db: Session = Depends(get_db),
) -> Page[AttendanceRecordRead]:
    items, total = AttendanceService(db).list_records(
        professor,
        course_id=course_id,
        student_id=student_id,
        session_id=session_id,
        status=record_status,
        date_from=date_from,
        date_to=date_to,
        offset=page.offset,
        limit=page.limit,
    )
    return _record_page(items, total, page)


@router.get(
    "/stats",
    response_model=AttendanceReport,
    summary="Get attendance statistics for my courses",
)
def attendance_stats(
    course_id: int | None = Query(default=None),
    date_from: date | None = Query(default=None),
    date_to: date | None = Query(default=None),
    professor: Professor = Depends(get_current_professor),
    db: Session = Depends(get_db),
) -> AttendanceReport:
    return AttendanceService(db).report(
        professor, course_id=course_id, date_from=date_from, date_to=date_to
    )


def _student_records(
    db: Session,
    student: Student,
    *,
    course_id: int | None,
    record_status: AttendanceStatus | None,
    date_from: date | None,
    date_to: date | None,
    page: PageParams,
) -> Page[AttendanceRecordRead]:
    items, total = AttendanceService(db).student_records(
        student,
        course_id=course_id,
        status=record_status,
        date_from=date_from,
        date_to=date_to,
        offset=page.offset,
        limit=page.limit,
    )
    return _record_page(items, total, page)


@router.get(
    "/me",
    response_model=Page[AttendanceRecordRead],
    summary="Get my attendance history",
)
def my_attendance(
    course_id: int | None = Query(default=None),
    record_status: AttendanceStatus | None = Query(default=None, alias="status"),
    date_from: date | None = Query(default=None),
    date_to: date | None = Query(default=None),
    page: PageParams = Depends(),
    student: Student = Depends(get_current_student),
    db: Session = Depends(get_db),
) -> Page[AttendanceRecordRead]:
    return _student_records(
        db,
        student,
        course_id=course_id,
        record_status=record_status,
        date_from=date_from,
        date_to=date_to,
        page=page,
    )


@router.get(
    "/me/presences",
    response_model=Page[AttendanceRecordRead],
    summary="Get my presence records",
)
def my_presences(
    course_id: int | None = Query(default=None),
    date_from: date | None = Query(default=None),
    date_to: date | None = Query(default=None),
    page: PageParams = Depends(),
    student: Student = Depends(get_current_student),
    db: Session = Depends(get_db),
) -> Page[AttendanceRecordRead]:
    return _student_records(
        db,
        student,
        course_id=course_id,
        record_status=AttendanceStatus.PRESENT,
        date_from=date_from,
        date_to=date_to,
        page=page,
    )


@router.get(
    "/me/absences",
    response_model=Page[AttendanceRecordRead],
    summary="Get my absence records",
)
def my_absences(
    course_id: int | None = Query(default=None),
    date_from: date | None = Query(default=None),
    date_to: date | None = Query(default=None),
    page: PageParams = Depends(),
    student: Student = Depends(get_current_student),
    db: Session = Depends(get_db),
) -> Page[AttendanceRecordRead]:
    return _student_records(
        db,
        student,
        course_id=course_id,
        record_status=AttendanceStatus.ABSENT,
        date_from=date_from,
        date_to=date_to,
        page=page,
    )


@router.get(
    "/me/lates",
    response_model=Page[AttendanceRecordRead],
    summary="Get my late records",
)
def my_late_records(
    course_id: int | None = Query(default=None),
    date_from: date | None = Query(default=None),
    date_to: date | None = Query(default=None),
    page: PageParams = Depends(),
    student: Student = Depends(get_current_student),
    db: Session = Depends(get_db),
) -> Page[AttendanceRecordRead]:
    return _student_records(
        db,
        student,
        course_id=course_id,
        record_status=AttendanceStatus.LATE,
        date_from=date_from,
        date_to=date_to,
        page=page,
    )


@router.get(
    "/me/stats",
    response_model=StudentAttendanceStats,
    summary="Get my attendance statistics",
)
def my_stats(
    student: Student = Depends(get_current_student),
    db: Session = Depends(get_db),
) -> StudentAttendanceStats:
    return AttendanceService(db).student_stats(student)
