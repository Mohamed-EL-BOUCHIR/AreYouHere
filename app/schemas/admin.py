from datetime import datetime
from enum import Enum

from pydantic import BaseModel, EmailStr, Field, model_validator

from app.models.enums import Role
from app.schemas.academic import GroupRead
from app.schemas.common import ORMModel


class ManagedRole(str, Enum):
    STUDENT = "student"
    PROFESSOR = "professor"

    @property
    def db_role(self) -> Role:
        return Role.STUDENT if self is ManagedRole.STUDENT else Role.PROFESSOR


class AdminUserCreate(BaseModel):
    email: EmailStr
    password: str = Field(min_length=8, max_length=128)
    first_name: str = Field(min_length=1, max_length=120)
    last_name: str = Field(min_length=1, max_length=120)
    role: ManagedRole
    is_active: bool = True
    student_number: str | None = Field(default=None, min_length=2, max_length=50)
    academic_group_id: int | None = None
    employee_number: str | None = Field(default=None, min_length=2, max_length=50)
    department: str | None = Field(default=None, max_length=150)

    @model_validator(mode="after")
    def validate_role_specific_fields(self) -> "AdminUserCreate":
        if self.role is ManagedRole.STUDENT:
            if not self.student_number:
                raise ValueError("student_number is required when role is 'student'")
        else:
            if not self.employee_number:
                raise ValueError("employee_number is required when role is 'professor'")
        return self


class AdminUserUpdate(BaseModel):
    email: EmailStr | None = None
    password: str | None = Field(default=None, min_length=8, max_length=128)
    first_name: str | None = Field(default=None, min_length=1, max_length=120)
    last_name: str | None = Field(default=None, min_length=1, max_length=120)
    is_active: bool | None = None
    student_number: str | None = Field(default=None, min_length=2, max_length=50)
    academic_group_id: int | None = None
    employee_number: str | None = Field(default=None, min_length=2, max_length=50)
    department: str | None = Field(default=None, max_length=150)


class StudentProfileRead(ORMModel):
    id: int
    student_number: str
    academic_group: GroupRead | None
    created_at: datetime
    updated_at: datetime


class ProfessorProfileRead(ORMModel):
    id: int
    employee_number: str
    department: str | None
    created_at: datetime
    updated_at: datetime


class AdminUserRead(ORMModel):
    id: int
    email: EmailStr
    first_name: str
    last_name: str
    full_name: str
    role: Role
    photo_path: str | None
    is_active: bool
    last_login_at: datetime | None
    created_at: datetime
    updated_at: datetime
    student: StudentProfileRead | None = None
    professor: ProfessorProfileRead | None = None


class DashboardStats(BaseModel):
    total_students: int
    total_professors: int
    total_courses: int
    total_sessions: int
    total_attendance_records: int
    total_absences: int
    present: int
    absent: int
    late: int
    attendance_rate: float
    absence_rate: float
