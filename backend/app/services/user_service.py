from sqlalchemy.orm import Session

from app.core.security import hash_password
from app.models.enrollment import Enrollment
from app.models.enums import Role
from app.models.professor import Professor
from app.models.student import Student
from app.models.user import User
from app.repositories.course_repository import CourseRepository
from app.repositories.enrollment_repository import EnrollmentRepository
from app.repositories.group_repository import GroupRepository
from app.repositories.professor_repository import ProfessorRepository
from app.repositories.student_repository import StudentRepository
from app.repositories.token_repository import TokenRepository
from app.repositories.user_repository import UserRepository
from app.schemas.admin import AdminUserCreate, AdminUserUpdate
from app.utils.exceptions import BadRequestError, ConflictError, NotFoundError
from app.utils.files import delete_document, save_user_photo


class UserService:
    def __init__(self, db: Session):
        self.db = db
        self.users = UserRepository(db)
        self.students = StudentRepository(db)
        self.professors = ProfessorRepository(db)
        self.groups = GroupRepository(db)
        self.courses = CourseRepository(db)
        self.enrollments = EnrollmentRepository(db)
        self.tokens = TokenRepository(db)

    def _normalize_email(self, email: str) -> str:
        return email.strip().lower()

    def _ensure_email_available(self, email: str, exclude_user_id: int | None = None) -> str:
        email = self._normalize_email(email)
        existing = self.users.get_by_email(email)
        if existing is not None and existing.id != exclude_user_id:
            raise ConflictError("An account with this email already exists")
        return email

    def list_users(
        self,
        *,
        role: Role | None = None,
        search: str | None = None,
        is_active: bool | None = None,
        offset: int = 0,
        limit: int = 20,
    ) -> tuple[list[User], int]:
        return self.users.list_users(
            role=role,
            search=search,
            is_active=is_active,
            offset=offset,
            limit=limit,
        )

    def get_user(self, user_id: int) -> User:
        user = self.users.get_with_profile(user_id)
        if user is None:
            raise NotFoundError("User not found")
        return user

    def get_student(self, student_id: int) -> Student:
        student = self.students.get_by_id(student_id)
        if student is None:
            raise NotFoundError("Student not found")
        return student

    def get_professor(self, professor_id: int) -> Professor:
        professor = self.professors.get_by_id(professor_id)
        if professor is None:
            raise NotFoundError("Professor not found")
        return professor

    def list_students(
        self,
        *,
        search: str | None = None,
        group_id: int | None = None,
        offset: int = 0,
        limit: int = 20,
    ) -> tuple[list[Student], int]:
        return self.students.list_students(
            search=search, group_id=group_id, offset=offset, limit=limit
        )

    def list_professors(
        self, *, search: str | None = None, offset: int = 0, limit: int = 20
    ) -> tuple[list[Professor], int]:
        return self.professors.list_professors(
            search=search, offset=offset, limit=limit
        )

    def _get_group(self, group_id: int | None):
        if group_id is None:
            return None
        group = self.groups.get_by_id(group_id)
        if group is None:
            raise NotFoundError("Academic group not found")
        return group

    def create_account(
        self,
        payload: AdminUserCreate,
        *,
        photo_data: bytes | None = None,
        photo_filename: str | None = None,
    ) -> User:
        role = payload.role.db_role
        if role not in (Role.STUDENT, Role.PROFESSOR):
            raise BadRequestError("Only student and professor accounts can be created")

        email = self._ensure_email_available(str(payload.email))

        if role is Role.STUDENT:
            if not photo_data:
                raise BadRequestError("A profile photo is required for students")
            student_number = (payload.student_number or "").strip()
            if not student_number:
                raise BadRequestError("A student number is required")
            if self.students.get_by_number(student_number) is not None:
                raise ConflictError("A student with this student number already exists")
            group = self._get_group(payload.academic_group_id)
            employee_number = None
            department = None
        else:
            employee_number = (payload.employee_number or "").strip()
            if not employee_number:
                raise BadRequestError("An employee number is required")
            if self.professors.get_by_employee_number(employee_number) is not None:
                raise ConflictError("A professor with this employee number already exists")
            department = payload.department.strip() if payload.department else None
            group = None
            student_number = None

        stored = None
        if photo_data is not None:
            stored = save_user_photo(
                photo_data, role=role, original_filename=photo_filename
            )

        try:
            user = User(
                email=email,
                hashed_password=hash_password(payload.password),
                first_name=payload.first_name.strip(),
                last_name=payload.last_name.strip(),
                role=role,
                is_active=payload.is_active,
                photo_path=stored.relative_path if stored else None,
            )
            self.users.create(user)

            if role is Role.STUDENT:
                student = Student(
                    user=user,
                    student_number=student_number,
                    academic_group=group,
                )
                self.students.create(student)
                if group is not None and user.is_active:
                    for course in self.courses.list_by_group(group.id):
                        if not self.enrollments.exists(student.id, course.id):
                            self.enrollments.create(
                                Enrollment(student=student, course=course)
                            )
            else:
                professor = Professor(
                    user=user,
                    employee_number=employee_number,
                    department=department,
                )
                self.professors.create(professor)

            self.db.commit()
        except Exception:
            self.db.rollback()
            if stored is not None:
                delete_document(stored.relative_path)
            raise

        return self.get_user(user.id)

    def _apply_user_updates(self, user: User, data: dict) -> None:
        if "email" in data and data["email"] is not None:
            email = self._ensure_email_available(str(data["email"]), exclude_user_id=user.id)
            if email != user.email:
                user.email = email
                self.tokens.revoke_all_user_tokens(user.id)
        if "first_name" in data and data["first_name"] is not None:
            user.first_name = data["first_name"].strip()
        if "last_name" in data and data["last_name"] is not None:
            user.last_name = data["last_name"].strip()
        if data.get("password"):
            user.hashed_password = hash_password(data["password"])
            self.tokens.revoke_all_user_tokens(user.id)
        if "is_active" in data and data["is_active"] is not None:
            user.is_active = data["is_active"]
            if not user.is_active:
                self.tokens.revoke_all_user_tokens(user.id)

    def _apply_student_updates(self, student: Student, data: dict) -> None:
        if "student_number" in data and data["student_number"] is not None:
            new_number = data["student_number"].strip()
            existing = self.students.get_by_number(new_number)
            if existing is not None and existing.id != student.id:
                raise ConflictError("A student with this student number already exists")
            student.student_number = new_number
        if "academic_group_id" in data:
            new_group = self._get_group(data["academic_group_id"])
            new_group_id = new_group.id if new_group is not None else None
            student.academic_group = new_group
            for existing in list(self.enrollments.list_by_student(student.id)):
                if (
                    existing.course.academic_group_id is not None
                    and existing.course.academic_group_id != new_group_id
                ):
                    self.enrollments.delete(existing)
            if new_group is not None and student.user.is_active:
                for course in self.courses.list_by_group(new_group.id):
                    if not self.enrollments.exists(student.id, course.id):
                        self.enrollments.create(
                            Enrollment(student=student, course=course)
                        )

    def _apply_professor_updates(self, professor: Professor, data: dict) -> None:
        if "employee_number" in data and data["employee_number"] is not None:
            new_number = data["employee_number"].strip()
            existing = self.professors.get_by_employee_number(new_number)
            if existing is not None and existing.id != professor.id:
                raise ConflictError("A professor with this employee number already exists")
            professor.employee_number = new_number
        if "department" in data:
            department = data["department"]
            professor.department = department.strip() if department else None

    def update_account(
        self,
        actor: User,
        user: User,
        payload: AdminUserUpdate,
        *,
        photo_data: bytes | None = None,
        photo_filename: str | None = None,
        remove_photo: bool = False,
    ) -> User:
        data = payload.model_dump(exclude_unset=True)
        if data.get("is_active") is False and user.id == actor.id:
            raise BadRequestError("You cannot deactivate your own account")

        self._apply_user_updates(user, data)

        if user.role is Role.STUDENT and user.student is not None:
            self._apply_student_updates(user.student, data)
        elif user.role is Role.PROFESSOR and user.professor is not None:
            self._apply_professor_updates(user.professor, data)

        old_photo = user.photo_path
        stored = None
        replaced = False
        if photo_data is not None:
            stored = save_user_photo(
                photo_data, role=user.role, original_filename=photo_filename
            )
            user.photo_path = stored.relative_path
            replaced = True
        elif remove_photo:
            if user.role is Role.STUDENT:
                raise BadRequestError("A student profile must keep a profile photo")
            user.photo_path = None
            replaced = True

        try:
            self.db.commit()
        except Exception:
            self.db.rollback()
            if stored is not None:
                delete_document(stored.relative_path)
            raise

        if replaced and old_photo and old_photo != user.photo_path:
            delete_document(old_photo)

        return self.get_user(user.id)

    def set_active(self, actor: User, user: User, active: bool) -> User:
        if user.id == actor.id and not active:
            raise BadRequestError("You cannot deactivate your own account")
        user.is_active = active
        if not active:
            self.tokens.revoke_all_user_tokens(user.id)
        self.db.commit()
        self.db.refresh(user)
        return user

    def delete_user(self, actor: User, user: User) -> None:
        if user.id == actor.id:
            raise BadRequestError("You cannot delete your own account")
        if (
            user.role == Role.STUDENT
            and user.student is not None
            and self.students.has_history(user.student.id)
        ):
            raise ConflictError(
                "This student has academic history. Deactivate the account instead."
            )
        if (
            user.role == Role.PROFESSOR
            and user.professor is not None
            and self.professors.has_history(user.professor.id)
        ):
            raise ConflictError(
                "This professor has academic history. Deactivate the account instead."
            )
        photo_path = user.photo_path
        self.users.delete(user)
        self.db.commit()
        if photo_path:
            delete_document(photo_path)
