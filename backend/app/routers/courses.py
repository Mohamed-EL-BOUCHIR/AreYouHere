from fastapi import APIRouter, Depends, Query, status
from sqlalchemy.orm import Session

from app.database.connection import get_db
from app.dependencies.authentication import get_current_user
from app.dependencies.authorization import require_admin, require_admin_or_professor
from app.models.course import Course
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
from app.utils.pagination import PageParams

router = APIRouter(prefix="/courses", tags=["Courses"])


@router.post(
    "",
    response_model=CourseRead,
    status_code=status.HTTP_201_CREATED,
    summary="Create a course (admin or professor)",
    description=(
        "Administrators may optionally assign the course to any professor through "
        "professor_id. Professors always create courses for themselves: professor_id "
        "is resolved from the authenticated user and cannot target another professor. "
        "Students cannot create courses."
    ),
    responses={
        401: {"description": "Missing or invalid authentication token"},
        403: {"description": "Students cannot create courses or professor spoofing"},
        404: {"description": "Assigned professor not found"},
        409: {"description": "Course code exists or professor is inactive"},
        422: {"description": "Invalid course payload"},
    },
)
def create_course(
    payload: CourseCreate,
    user: User = Depends(require_admin_or_professor),
    db: Session = Depends(get_db),
) -> Course:
    return AcademicService(db).create_course(payload, user)


@router.get(
    "",
    response_model=Page[CourseRead],
    summary="List all courses (admin only)",
    description="Administrators can search, filter and paginate every course.",
    responses={403: {"description": "Administrator role required"}},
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
    summary="Get a course (admin, assigned professor or enrolled student)",
    description=(
        "Administrators can inspect any course. Professors can inspect their own "
        "courses only. Students can inspect courses they are enrolled in."
    ),
    responses={
        403: {"description": "Course is not accessible to the current user"},
        404: {"description": "Course not found"},
    },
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
    summary="Update a course (admin or assigned professor)",
    description=(
        "Administrators can update any course, including professor assignment. "
        "Professors can update their own course details but cannot assign or unassign "
        "a professor. Students have no access."
    ),
    responses={
        401: {"description": "Missing or invalid authentication token"},
        403: {"description": "Not an administrator or not assigned to this course"},
        404: {"description": "Course or assigned professor not found"},
        409: {"description": "Course code exists or professor is inactive"},
        422: {"description": "Invalid update payload"},
    },
)
def update_course(
    course_id: int,
    payload: CourseUpdate,
    user: User = Depends(require_admin_or_professor),
    db: Session = Depends(get_db),
) -> Course:
    return AcademicService(db).update_course(course_id, payload, user)


@router.delete(
    "/{course_id}",
    response_model=Message,
    summary="Delete a course (admin only)",
    description="Administrators can delete courses that have no attendance sessions.",
    responses={
        403: {"description": "Administrator role required"},
        404: {"description": "Course not found"},
        409: {"description": "Course has attendance sessions"},
    },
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
    summary="Assign or unassign a professor (admin only)",
    description="Administrators can assign any active professor or unassign the course.",
    responses={
        403: {"description": "Administrator role required"},
        404: {"description": "Course or professor not found"},
        409: {"description": "Cannot assign an inactive professor"},
    },
)
def assign_professor(
    course_id: int,
    payload: ProfessorAssignment,
    user: User = Depends(require_admin),
    db: Session = Depends(get_db),
) -> Course:
    return AcademicService(db).update_course(
        course_id, CourseUpdate(professor_id=payload.professor_id), user
    )


@router.get(
    "/{course_id}/students",
    response_model=Page[StudentRead],
    summary="List students enrolled in a course (admin or assigned professor)",
    description=(
        "Administrators can inspect any course roster. Professors can inspect rosters "
        "of their own courses only. Students have no access."
    ),
    responses={
        403: {"description": "Not an administrator or not assigned to this course"},
        404: {"description": "Course not found"},
    },
)
def course_students(
    course_id: int,
    page: PageParams = Depends(),
    user: User = Depends(require_admin_or_professor),
    db: Session = Depends(get_db),
) -> Page[StudentRead]:
    service = AcademicService(db)
    course = service.course_for_manager(course_id, user)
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
    summary="List course enrollments (admin or assigned professor)",
    description=(
        "Administrators can list enrollments for any course. Professors can list "
        "enrollments of their own courses only. Students have no access."
    ),
    responses={
        403: {"description": "Not an administrator or not assigned to this course"},
        404: {"description": "Course not found"},
    },
)
def list_enrollments(
    course_id: int,
    page: PageParams = Depends(),
    user: User = Depends(require_admin_or_professor),
    db: Session = Depends(get_db),
) -> Page[EnrollmentRead]:
    service = AcademicService(db)
    course = service.course_for_manager(course_id, user)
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
    summary="Enroll a student in a course (admin only)",
    responses={
        403: {"description": "Administrator role required"},
        404: {"description": "Course or student not found"},
        409: {"description": "Student already enrolled or inactive"},
    },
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
    summary="Remove a student from a course (admin only)",
    responses={
        403: {"description": "Administrator role required"},
        404: {"description": "Course or enrollment not found"},
    },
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
