from datetime import datetime

from pydantic import EmailStr, Field

from app.schemas.academic import GroupRead
from app.schemas.common import ORMModel
from app.schemas.user import UserRead


class StudentCreate(ORMModel):
    email: EmailStr = Field(examples=["student@example.com"])
    password: str = Field(min_length=8, max_length=128, examples=["Password123!"])
    first_name: str = Field(min_length=1, max_length=120, examples=["Student"])
    last_name: str = Field(min_length=1, max_length=120, examples=["One"])
    student_number: str = Field(min_length=2, max_length=50, examples=["STU-001"])
    academic_group_id: int | None = None


class StudentUpdate(ORMModel):
    email: EmailStr | None = None
    password: str | None = Field(default=None, min_length=8, max_length=128)
    first_name: str | None = Field(default=None, min_length=1, max_length=120)
    last_name: str | None = Field(default=None, min_length=1, max_length=120)
    student_number: str | None = Field(default=None, min_length=2, max_length=50)
    academic_group_id: int | None = None
    is_active: bool | None = None


class StudentRead(ORMModel):
    id: int
    student_number: str
    academic_group: GroupRead | None
    user: UserRead
    created_at: datetime
    updated_at: datetime


class StudentSummary(ORMModel):
    id: int
    student_number: str
    full_name: str
    email: EmailStr
