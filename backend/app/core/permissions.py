from app.models.course import Course
from app.models.enums import Role
from app.models.professor import Professor
from app.utils.exceptions import ForbiddenError


def has_role(role: Role, *allowed: Role) -> bool:
    return role in allowed


def ensure_course_owner(professor: Professor, course: Course) -> None:
    if course.professor_id != professor.id:
        raise ForbiddenError("You are not assigned to this course")


def ensure_student_owns(user_id: int, resource_user_id: int) -> None:
    if user_id != resource_user_id:
        raise ForbiddenError("You can only access your own data")
