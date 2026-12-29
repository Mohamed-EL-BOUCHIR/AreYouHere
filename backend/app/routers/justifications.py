from fastapi import APIRouter, Depends, File, Form, Query, UploadFile
from fastapi.exceptions import RequestValidationError
from pydantic import ValidationError
from fastapi.responses import FileResponse
from sqlalchemy.orm import Session

from app.core.config import settings
from app.database.connection import get_db
from app.dependencies.authentication import get_current_user
from app.dependencies.authorization import (
    get_current_professor,
    get_current_student,
    require_admin_or_professor,
)
from app.models.absence_justification import AbsenceJustification
from app.models.enums import JustificationStatus
from app.models.professor import Professor
from app.models.student import Student
from app.models.user import User
from app.schemas.common import Message, Page
from app.schemas.justification import (
    JustificationCreate,
    JustificationRead,
    JustificationReview,
)
from app.services.justification_service import JustificationService
from app.utils.exceptions import NotFoundError
from app.utils.files import read_upload_limited, resolve_document
from app.utils.pagination import PageParams

router = APIRouter(prefix="/justifications", tags=["Absence Justifications"])


def _page(
    items: list[AbsenceJustification], total: int, page: PageParams
) -> Page[JustificationRead]:
    return Page[JustificationRead].create(
        [JustificationRead.model_validate(item) for item in items],
        total,
        page.page,
        page.size,
    )


@router.post(
    "",
    response_model=JustificationRead,
    status_code=201,
    summary="Submit an absence justification",
    description="Submit a claim for one of your own ABSENT or LATE attendance records, optionally with a supporting PDF, JPEG or PNG document.",
)
async def submit_justification(
    attendance_record_id: int = Form(...),
    description: str = Form(default=""),
    file: UploadFile | None = File(default=None),
    student: Student = Depends(get_current_student),
    db: Session = Depends(get_db),
) -> AbsenceJustification:
    try:
        payload = JustificationCreate(
            attendance_record_id=attendance_record_id, description=description
        )
    except ValidationError as exc:
        raise RequestValidationError(exc.errors()) from exc
    file_data = None
    original_filename = None
    if file is not None:
        file_data = await read_upload_limited(file, settings.MAX_UPLOAD_SIZE)
        original_filename = file.filename
    return JustificationService(db).submit(
        student,
        attendance_record_id=payload.attendance_record_id,
        description=payload.description,
        file_data=file_data,
        original_filename=original_filename,
    )


@router.get(
    "/me",
    response_model=Page[JustificationRead],
    summary="List my justifications",
)
def my_justifications(
    status_filter: JustificationStatus | None = Query(default=None, alias="status"),
    page: PageParams = Depends(),
    student: Student = Depends(get_current_student),
    db: Session = Depends(get_db),
) -> Page[JustificationRead]:
    items, total = JustificationService(db).list_student(
        student, status=status_filter, offset=page.offset, limit=page.limit
    )
    return _page(items, total, page)


@router.get(
    "",
    response_model=Page[JustificationRead],
    summary="List justifications for review",
    description="Professors see justifications related to their courses. Administrators see all justifications.",
)
def list_justifications(
    status_filter: JustificationStatus | None = Query(default=None, alias="status"),
    page: PageParams = Depends(),
    user: User = Depends(require_admin_or_professor),
    db: Session = Depends(get_db),
) -> Page[JustificationRead]:
    items, total = JustificationService(db).list_reviewer(
        user, status=status_filter, offset=page.offset, limit=page.limit
    )
    return _page(items, total, page)


@router.get(
    "/{justification_id}",
    response_model=JustificationRead,
    summary="Get a justification",
)
def get_justification(
    justification_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> AbsenceJustification:
    return JustificationService(db).get_for_actor(user, justification_id)


@router.patch(
    "/{justification_id}/review",
    response_model=JustificationRead,
    summary="Approve or reject a justification",
    description="Approve or reject a pending justification for a course assigned to the authenticated professor. The original attendance record is never modified.",
)
def review_justification(
    justification_id: int,
    payload: JustificationReview,
    professor: Professor = Depends(get_current_professor),
    db: Session = Depends(get_db),
) -> AbsenceJustification:
    return JustificationService(db).review(professor, justification_id, payload)


@router.delete(
    "/{justification_id}",
    response_model=Message,
    summary="Cancel a pending justification",
)
def cancel_justification(
    justification_id: int,
    student: Student = Depends(get_current_student),
    db: Session = Depends(get_db),
) -> Message:
    JustificationService(db).cancel(student, justification_id)
    return Message(detail="Justification cancelled successfully")


@router.get(
    "/{justification_id}/document",
    summary="Download a justification document",
    response_class=FileResponse,
)
def download_document(
    justification_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> FileResponse:
    justification = JustificationService(db).get_for_actor(user, justification_id)
    if not justification.document_path:
        raise NotFoundError("This justification has no document")
    path = resolve_document(justification.document_path)
    if not path.is_file():
        raise NotFoundError("Document file not found")
    return FileResponse(
        path,
        media_type=justification.document_content_type,
        filename=justification.document_filename,
        content_disposition_type="attachment",
    )
