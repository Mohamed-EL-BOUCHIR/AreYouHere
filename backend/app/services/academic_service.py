from sqlalchemy.orm import Session

from app.models.academic_group import AcademicGroup
from app.models.course import Course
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
from app.schemas.academic import GroupCreate, GroupUpdate
from app.schemas.course import CourseCreate, CourseUpdate
from app.utils.exceptions import ConflictError, ForbiddenError, NotFoundError


class AcademicService:
    def __init__(self, db: Session):
        self.db = db
        self.groups = GroupRepository(db)
        self.courses = CourseRepository(db)
        self.professors = ProfessorRepository(db)
        self.students = StudentRepository(db)
        self.enrollments = EnrollmentRepository(db)

    def list_groups(self) -> list[AcademicGroup]:
        return self.groups.list_groups()

    def get_group(self, group_id: int) -> AcademicGroup:
        group = self.groups.get_by_id(group_id)
        if group is None:
            raise NotFoundError("Academic group not found")
        return group

    def create_group(self, payload: GroupCreate) -> AcademicGroup:
        if self.groups.get_by_name(payload.name) is not None:
            raise ConflictError("An academic group with this name already exists")
        group = AcademicGroup(
            name=payload.name.strip(),
            description=payload.description.strip() if payload.description else None,
        )
        self.groups.create(group)
        self.db.commit()
        self.db.refresh(group)
        return group

    def update_group(self, group: AcademicGroup, payload: GroupUpdate) -> AcademicGroup:
        data = payload.model_dump(exclude_unset=True)
        if "name" in data and data["name"] is not None:
            existing = self.groups.get_by_name(data["name"])
            if existing is not None and existing.id != group.id:
                raise ConflictError("An academic group with this name already exists")
            group.name = data["name"].strip()
        if "description" in data:
            group.description = (
                data["description"].strip() if data["description"] else None
            )
        self.db.commit()
        self.db.refresh(group)
        return group

    def delete_group(self, group: AcademicGroup) -> None:
        self.groups.detach_students(group.id)
        self.groups.delete(group)
        self.db.commit()

    def list_courses(
        self,
        *,
        search: str | None = None,
        professor_id: int | None = None,
        is_active: bool | None = None,
        offset: int = 0,
        limit: int = 20,
    ) -> tuple[list[Course], int]:
        return self.courses.list_courses(
            search=search,
            professor_id=professor_id,
            is_active=is_active,
            offset=offset,
            limit=limit,
        )

    def get_course(self, course_id: int) -> Course:
        course = self.courses.get_by_id(course_id)
        if course is None:
            raise NotFoundError("Course not found")
        return course

    def _validate_professor(self, professor_id: int | None) -> Professor | None:
        if professor_id is None:
            return None
        professor = self.professors.get_by_id(professor_id)
        if professor is None:
            raise NotFoundError("Professor not found")
        if not professor.user.is_active:
            raise ConflictError("Cannot assign an inactive professor")
        return professor

    def professor_for_user(self, user: User) -> Professor:
        professor = self.professors.get_by_user_id(user.id)
        if professor is None:
            raise NotFoundError("Professor profile not found")
        return professor

    def create_course(self, payload: CourseCreate, user: User) -> Course:
        if user.role == Role.ADMIN:
            professor = self._validate_professor(payload.professor_id)
        elif user.role == Role.PROFESSOR:
            professor = self.professor_for_user(user)
            if payload.professor_id is not None and payload.professor_id != professor.id:
                raise ForbiddenError(
                    "Professors cannot create courses for another professor"
                )
        else:
            raise ForbiddenError("Insufficient role permissions")

        if self.courses.get_by_code(payload.code) is not None:
            raise ConflictError("A course with this code already exists")
        course = Course(
            code=payload.code.strip().upper(),
            name=payload.name.strip(),
            description=payload.description.strip() if payload.description else None,
            credits=payload.credits,
            is_active=payload.is_active,
            professor=professor,
        )
        self.courses.create(course)
        self.db.commit()
        return self.get_course(course.id)

    def update_course(
        self, course_id: int, payload: CourseUpdate, user: User
    ) -> Course:
        course = self.course_for_manager(course_id, user)
        if user.role == Role.PROFESSOR and "professor_id" in payload.model_fields_set:
            raise ForbiddenError("Only administrators can assign a professor")

        data = payload.model_dump(exclude_unset=True)
        if "code" in data and data["code"] is not None:
            new_code = data["code"].strip().upper()
            existing = self.courses.get_by_code(new_code)
            if existing is not None and existing.id != course.id:
                raise ConflictError("A course with this code already exists")
            course.code = new_code
        if "name" in data and data["name"] is not None:
            course.name = data["name"].strip()
        if "description" in data:
            course.description = (
                data["description"].strip() if data["description"] else None
            )
        if "credits" in data and data["credits"] is not None:
            course.credits = data["credits"]
        if "is_active" in data and data["is_active"] is not None:
            course.is_active = data["is_active"]
        if "professor_id" in data:
            course.professor = self._validate_professor(data["professor_id"])
        self.db.commit()
        return self.get_course(course.id)

    def delete_course(self, course: Course) -> None:
        if self.courses.has_sessions(course.id):
            raise ConflictError(
                "This course has attendance sessions and cannot be deleted"
            )
        self.courses.delete(course)
        self.db.commit()

    def course_for_manager(self, course_id: int, user: User) -> Course:
        course = self.get_course(course_id)
        if user.role == Role.ADMIN:
            return course
        if user.role == Role.PROFESSOR:
            professor = self.professor_for_user(user)
            if course.professor_id != professor.id:
                raise ForbiddenError("You are not assigned to this course")
            return course
        raise ForbiddenError("Insufficient role permissions")

    def course_for_user(self, course_id: int, user: User) -> Course:
        if user.role in (Role.ADMIN, Role.PROFESSOR):
            return self.course_for_manager(course_id, user)
        course = self.get_course(course_id)
        student = self.students.get_by_user_id(user.id)
        if student is None or not self.enrollments.exists(student.id, course.id):
            raise ForbiddenError("You are not enrolled in this course")
        return course

    def professor_courses(self, professor: Professor) -> list[Course]:
        return self.courses.list_by_professor(professor.id)

    def student_courses(self, student: Student) -> list[Course]:
        return [
            enrollment.course for enrollment in self.enrollments.list_by_student(student.id)
        ]

    def courses_for_user(self, user: User) -> list[Course]:
        if user.role == Role.ADMIN:
            return self.courses.list_all()
        if user.role == Role.PROFESSOR:
            professor = self.professors.get_by_user_id(user.id)
            return self.courses.list_by_professor(professor.id) if professor else []
        student = self.students.get_by_user_id(user.id)
        if student is None:
            return []
        return [
            enrollment.course for enrollment in self.enrollments.list_by_student(student.id)
        ]

    def course_students(self, course: Course) -> list[Student]:
        return self.students.list_by_course(course.id)

    def list_enrollments(self, course: Course) -> list[Enrollment]:
        return self.enrollments.list_by_course(course.id)

    def add_enrollment(self, course: Course, student_id: int) -> Enrollment:
        student = self.students.get_by_id(student_id)
        if student is None:
            raise NotFoundError("Student not found")
        if not student.user.is_active:
            raise ConflictError("Cannot enroll an inactive student")
        if self.enrollments.exists(student.id, course.id):
            raise ConflictError("Student is already enrolled in this course")
        enrollment = Enrollment(student=student, course=course)
        self.enrollments.create(enrollment)
        self.db.commit()
        self.db.refresh(enrollment)
        return enrollment

    def remove_enrollment(self, course: Course, student_id: int) -> None:
        enrollment = self.enrollments.get(student_id, course.id)
        if enrollment is None:
            raise NotFoundError("Enrollment not found")
        self.enrollments.delete(enrollment)
        self.db.commit()
