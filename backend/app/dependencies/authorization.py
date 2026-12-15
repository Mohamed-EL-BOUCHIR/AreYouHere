from fastapi import Depends
from sqlalchemy.orm import Session

from app.database.connection import get_db
from app.dependencies.authentication import get_current_user
from app.models.enums import Role
from app.models.professor import Professor
from app.models.student import Student
from app.models.user import User
from app.repositories.professor_repository import ProfessorRepository
from app.repositories.student_repository import StudentRepository
from app.utils.exceptions import ForbiddenError, NotFoundError


class RoleChecker:
    def __init__(self, *allowed_roles: Role):
        self.allowed_roles = allowed_roles

    def __call__(self, user: User = Depends(get_current_user)) -> User:
        if user.role not in self.allowed_roles:
            raise ForbiddenError("Insufficient role permissions")
        return user


require_admin = RoleChecker(Role.ADMIN)
require_professor = RoleChecker(Role.PROFESSOR)
require_student = RoleChecker(Role.STUDENT)
require_admin_or_professor = RoleChecker(Role.ADMIN, Role.PROFESSOR)
require_authenticated = get_current_user


def get_current_student(
    user: User = Depends(require_student),
    db: Session = Depends(get_db),
) -> Student:
    student = StudentRepository(db).get_by_user_id(user.id)
    if student is None:
        raise NotFoundError("Student profile not found")
    return student


def get_current_professor(
    user: User = Depends(require_professor),
    db: Session = Depends(get_db),
) -> Professor:
    professor = ProfessorRepository(db).get_by_user_id(user.id)
    if professor is None:
        raise NotFoundError("Professor profile not found")
    return professor
