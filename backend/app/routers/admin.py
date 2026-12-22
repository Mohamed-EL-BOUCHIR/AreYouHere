import mimetypes

from fastapi import APIRouter, Depends, File, Form, Query, UploadFile, status
from fastapi.responses import FileResponse
from fastapi.exceptions import RequestValidationError
from pydantic import EmailStr, ValidationError
from sqlalchemy.orm import Session

from app.core.config import settings
from app.database.connection import get_db
from app.dependencies.authorization import require_admin
from app.models.enums import Role
from app.models.user import User
from app.schemas.academic import GroupCreate, GroupRead, GroupUpdate
from app.schemas.admin import (
    AdminUserCreate,
    AdminUserRead,
    AdminUserUpdate,
    DashboardStats,
    ManagedRole,
)
from app.schemas.common import Message, Page
from app.schemas.student import StudentRead
from app.services.academic_service import AcademicService
from app.services.admin_service import AdminService
from app.services.user_service import UserService
from app.utils.exceptions import NotFoundError
from app.utils.files import read_upload_limited, resolve_document
from app.utils.pagination import PageParams

router = APIRouter(prefix="/admin", tags=["Administration"])


async def _read_photo(photo: UploadFile | None) -> tuple[bytes | None, str | None]:
    if photo is None:
        return None, None
    data = await read_upload_limited(photo, settings.MAX_PHOTO_SIZE)
    return data, photo.filename


@router.get(
    "/dashboard",
    response_model=DashboardStats,
    summary="Get dashboard statistics",
)
def dashboard(
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
) -> DashboardStats:
    return AdminService(db).dashboard()


@router.post(
    "/users",
    response_model=AdminUserRead,
    status_code=status.HTTP_201_CREATED,
    summary="Create a student or professor account",
    description=(
        "Create a managed account with a required role. A profile photo is mandatory "
        "for students and optional for professors. Only student and professor accounts "
        "can be created through this endpoint. Administrator accounts cannot be created."
    ),
    responses={
        400: {"description": "Missing required student photo or invalid academic data"},
        409: {"description": "Duplicate email, student number or employee number"},
        413: {"description": "Photo exceeds 5 MB"},
        415: {"description": "Photo is not a valid JPEG/JPG/PNG image"},
        422: {"description": "Invalid form fields or role"},
    },
)
async def create_user(
    role: ManagedRole = Form(..., description="student or professor"),
    email: EmailStr = Form(...),
    password: str = Form(...),
    first_name: str = Form(...),
    last_name: str = Form(...),
    is_active: bool = Form(True),
    student_number: str | None = Form(default=None),
    academic_group_id: int | None = Form(default=None),
    employee_number: str | None = Form(default=None),
    department: str | None = Form(default=None),
    photo: UploadFile | None = File(
        default=None,
        description="Required for students, optional for professors. JPEG/JPG/PNG, max 5 MB.",
    ),
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
) -> User:
    try:
        payload = AdminUserCreate(
            role=role,
            email=email,
            password=password,
            first_name=first_name,
            last_name=last_name,
            is_active=is_active,
            student_number=student_number,
            academic_group_id=academic_group_id,
            employee_number=employee_number,
            department=department,
        )
    except ValidationError as exc:
        raise RequestValidationError(exc.errors()) from exc

    photo_data, photo_filename = await _read_photo(photo)
    return UserService(db).create_account(
        payload, photo_data=photo_data, photo_filename=photo_filename
    )


@router.get("/users", response_model=Page[AdminUserRead], summary="List accounts")
def list_users(
    role: Role | None = Query(default=None),
    search: str | None = Query(default=None, max_length=100),
    is_active: bool | None = Query(default=None),
    page: PageParams = Depends(),
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
) -> Page[AdminUserRead]:
    items, total = UserService(db).list_users(
        role=role,
        search=search,
        is_active=is_active,
        offset=page.offset,
        limit=page.limit,
    )
    return Page[AdminUserRead].create(
        [AdminUserRead.model_validate(item) for item in items], total, page.page, page.size
    )


@router.get(
    "/users/{user_id}/photo",
    summary="Download an account profile photo",
    response_class=FileResponse,
)
def get_user_photo(
    user_id: int,
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
) -> FileResponse:
    user = UserService(db).get_user(user_id)
    if not user.photo_path:
        raise NotFoundError("This account has no profile photo")
    path = resolve_document(user.photo_path)
    if not path.is_file():
        raise NotFoundError("Profile photo not found")
    media_type = mimetypes.guess_type(path.name)[0] or "application/octet-stream"
    return FileResponse(path, media_type=media_type, filename=path.name)


@router.get(
    "/users/{user_id}",
    response_model=AdminUserRead,
    summary="Get account details",
)
def get_user(
    user_id: int,
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
) -> User:
    return UserService(db).get_user(user_id)


@router.patch(
    "/users/{user_id}",
    response_model=AdminUserRead,
    summary="Update an account",
    description=(
        "Update common account fields and the role-specific profile. The account role "
        "is immutable. A new photo replaces the previous one; omit it to keep the "
        "current photo. Students must keep a profile photo."
    ),
    responses={
        400: {"description": "Invalid account update or attempt to remove a student photo"},
        409: {"description": "Duplicate email, student number or employee number"},
        413: {"description": "Photo exceeds 5 MB"},
        415: {"description": "Photo is not a valid JPEG/JPG/PNG image"},
        422: {"description": "Invalid form fields"},
    },
)
async def update_user(
    user_id: int,
    email: EmailStr | None = Form(default=None),
    password: str | None = Form(default=None),
    first_name: str | None = Form(default=None),
    last_name: str | None = Form(default=None),
    is_active: bool | None = Form(default=None),
    student_number: str | None = Form(default=None),
    academic_group_id: int | None = Form(default=None),
    clear_academic_group: bool = Form(default=False),
    employee_number: str | None = Form(default=None),
    department: str | None = Form(default=None),
    photo: UploadFile | None = File(
        default=None,
        description="Replacement photo. JPEG/JPG/PNG, max 5 MB. Omit to keep the current one.",
    ),
    remove_photo: bool = Form(default=False),
    actor: User = Depends(require_admin),
    db: Session = Depends(get_db),
) -> User:
    data: dict = {}
    if email is not None:
        data["email"] = email
    if password is not None:
        data["password"] = password
    if first_name is not None:
        data["first_name"] = first_name
    if last_name is not None:
        data["last_name"] = last_name
    if is_active is not None:
        data["is_active"] = is_active
    if student_number is not None:
        data["student_number"] = student_number
    if clear_academic_group:
        data["academic_group_id"] = None
    elif academic_group_id is not None:
        data["academic_group_id"] = academic_group_id
    if employee_number is not None:
        data["employee_number"] = employee_number
    if department is not None:
        data["department"] = department

    try:
        payload = AdminUserUpdate(**data)
    except ValidationError as exc:
        raise RequestValidationError(exc.errors()) from exc

    photo_data, photo_filename = await _read_photo(photo)
    service = UserService(db)
    return service.update_account(
        actor,
        service.get_user(user_id),
        payload,
        photo_data=photo_data,
        photo_filename=photo_filename,
        remove_photo=remove_photo,
    )


@router.post(
    "/users/{user_id}/activate",
    response_model=AdminUserRead,
    summary="Activate an account",
)
def activate_user(
    user_id: int,
    actor: User = Depends(require_admin),
    db: Session = Depends(get_db),
) -> User:
    service = UserService(db)
    return service.set_active(actor, service.get_user(user_id), True)


@router.post(
    "/users/{user_id}/deactivate",
    response_model=AdminUserRead,
    summary="Deactivate an account",
)
def deactivate_user(
    user_id: int,
    actor: User = Depends(require_admin),
    db: Session = Depends(get_db),
) -> User:
    service = UserService(db)
    return service.set_active(actor, service.get_user(user_id), False)


@router.delete(
    "/users/{user_id}",
    response_model=Message,
    summary="Delete an account",
)
def delete_user(
    user_id: int,
    actor: User = Depends(require_admin),
    db: Session = Depends(get_db),
) -> Message:
    service = UserService(db)
    service.delete_user(actor, service.get_user(user_id))
    return Message(detail="Account deleted successfully")


@router.get(
    "/groups",
    response_model=list[GroupRead],
    summary="List academic groups",
)
def list_groups(
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
) -> list:
    return AcademicService(db).list_groups()


@router.post(
    "/groups",
    response_model=GroupRead,
    status_code=status.HTTP_201_CREATED,
    summary="Create an academic group",
)
def create_group(
    payload: GroupCreate,
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
) -> object:
    return AcademicService(db).create_group(payload)


@router.get(
    "/groups/{group_id}",
    response_model=GroupRead,
    summary="Get an academic group",
)
def get_group(
    group_id: int,
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
) -> object:
    return AcademicService(db).get_group(group_id)


@router.patch(
    "/groups/{group_id}",
    response_model=GroupRead,
    summary="Update an academic group",
)
def update_group(
    group_id: int,
    payload: GroupUpdate,
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
) -> object:
    service = AcademicService(db)
    return service.update_group(service.get_group(group_id), payload)


@router.delete(
    "/groups/{group_id}",
    response_model=Message,
    summary="Delete an academic group",
)
def delete_group(
    group_id: int,
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
) -> Message:
    service = AcademicService(db)
    service.delete_group(service.get_group(group_id))
    return Message(detail="Academic group deleted successfully")


@router.get(
    "/groups/{group_id}/students",
    response_model=Page[StudentRead],
    summary="List students in an academic group",
)
def group_students(
    group_id: int,
    page: PageParams = Depends(),
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
) -> Page[StudentRead]:
    service = AcademicService(db)
    service.get_group(group_id)
    user_service = UserService(db)
    items, total = user_service.list_students(
        group_id=group_id, offset=page.offset, limit=page.limit
    )
    return Page[StudentRead].create(
        [StudentRead.model_validate(item) for item in items], total, page.page, page.size
    )
