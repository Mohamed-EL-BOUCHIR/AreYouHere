from fastapi import APIRouter, Depends, Query, status
from sqlalchemy.orm import Session

from app.database.connection import get_db
from app.dependencies.authentication import get_current_user
from app.dependencies.authorization import require_admin, require_admin_or_professor
from app.models.course import Course
from app.models.enums import Role
from app.models.user import User
from app.schemas.academic import EnrollmentCreate, EnrollmentRead
from app.schemas.common import Message, Page
from app.schemas.course import (
    CourseCreate,
    CourseRead,
    CourseUpdate,
    ProfessorAssignment,
)
from app.schemas.student import StudentRead
from app.services.academic_service import AcademicService
from app.utils.exceptions import ForbiddenError
from app.utils.pagination import PageParams

router = APIRouter(prefix="/courses", tags=["Courses"])


@router.post(
    "",
    response_model=CourseRead,
    status_code=status.HTTP_201_CREATED,
    summary="Create a course",
)
def create_course(
    payload: CourseCreate,
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
) -> Course:
    return AcademicService(db).create_course(payload)


@router.get(
    "",
    response_model=Page[CourseRead],
    summary="List all courses",
)
def list_courses(
    search: str | None = Query(default=None, max_length=100),
    professor_id: int | None = Query(default=None),
    is_active: bool | None = Query(default=None),
    page: PageParams = Depends(),
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
) -> Page[CourseRead]:
    items, total = AcademicService(db).list_courses(
        search=search,
        professor_id=professor_id,
        is_active=is_active,
        offset=page.offset,
        limit=page.limit,
    )
    return Page[CourseRead].create(
        [CourseRead.model_validate(item) for item in items], total, page.page, page.size
    )


@router.get(
    "/mine",
    response_model=list[CourseRead],
    summary="List my courses",
    description="Administrators see all courses, professors see assigned courses, and students see enrolled courses.",
)
def my_courses(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> list[Course]:
    return AcademicService(db).courses_for_user(user)


@router.get(
    "/{course_id}",
    response_model=CourseRead,
    summary="Get a course",
)
def get_course(
    course_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> Course:
    return AcademicService(db).course_for_user(course_id, user)


@router.patch(
    "/{course_id}",
    response_model=CourseRead,
    summary="Update a course",
)
def update_course(
    course_id: int,
    payload: CourseUpdate,
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
) -> Course:
    service = AcademicService(db)
    return service.update_course(service.get_course(course_id), payload)


@router.delete(
    "/{course_id}",
    response_model=Message,
    summary="Delete a course",
)
def delete_course(
    course_id: int,
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
) -> Message:
    service = AcademicService(db)
    service.delete_course(service.get_course(course_id))
    return Message(detail="Course deleted successfully")


@router.patch(
    "/{course_id}/professor",
    response_model=CourseRead,
    summary="Assign or unassign a professor",
)
def assign_professor(
    course_id: int,
    payload: ProfessorAssignment,
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
) -> Course:
    service = AcademicService(db)
    course = service.get_course(course_id)
    return service.update_course(
        course, CourseUpdate(professor_id=payload.professor_id)
    )


@router.get(
    "/{course_id}/students",
    response_model=Page[StudentRead],
    summary="List students enrolled in a course",
)
def course_students(
    course_id: int,
    page: PageParams = Depends(),
    user: User = Depends(require_admin_or_professor),
    db: Session = Depends(get_db),
) -> Page[StudentRead]:
    service = AcademicService(db)
    course = service.course_for_user(course_id, user)
    if user.role == Role.STUDENT:
        raise ForbiddenError("Students cannot list course rosters")
    students = service.course_students(course)
    total = len(students)
    page_items = students[page.offset : page.offset + page.size]
    return Page[StudentRead].create(
        [StudentRead.model_validate(item) for item in page_items],
        total,
        page.page,
        page.size,
    )


@router.get(
    "/{course_id}/enrollments",
    response_model=Page[EnrollmentRead],
    summary="List course enrollments",
)
def list_enrollments(
    course_id: int,
    page: PageParams = Depends(),
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
) -> Page[EnrollmentRead]:
    service = AcademicService(db)
    course = service.get_course(course_id)
    enrollments = service.list_enrollments(course)
    total = len(enrollments)
    page_items = enrollments[page.offset : page.offset + page.size]
    return Page[EnrollmentRead].create(
        [EnrollmentRead.model_validate(item) for item in page_items],
        total,
        page.page,
        page.size,
    )


@router.post(
    "/{course_id}/enrollments",
    response_model=EnrollmentRead,
    status_code=status.HTTP_201_CREATED,
    summary="Enroll a student in a course",
)
def add_enrollment(
    course_id: int,
    payload: EnrollmentCreate,
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
) -> object:
    service = AcademicService(db)
    course = service.get_course(course_id)
    return service.add_enrollment(course, payload.student_id)


@router.delete(
    "/{course_id}/enrollments/{student_id}",
    response_model=Message,
    summary="Remove a student from a course",
)
def remove_enrollment(
    course_id: int,
    student_id: int,
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
) -> Message:
    service = AcademicService(db)
    service.remove_enrollment(service.get_course(course_id), student_id)
    return Message(detail="Enrollment removed successfully")
