from datetime import datetime

from pydantic import EmailStr, Field

from app.schemas.common import ORMModel
from app.schemas.user import UserRead


class ProfessorCreate(ORMModel):
    email: EmailStr = Field(examples=["professor@example.com"])
    password: str = Field(min_length=8, max_length=128, examples=["Password123!"])
    first_name: str = Field(min_length=1, max_length=120, examples=["Professor"])
    last_name: str = Field(min_length=1, max_length=120, examples=["One"])
    employee_number: str = Field(min_length=2, max_length=50, examples=["EMP-001"])
    department: str | None = Field(default=None, max_length=150)


class ProfessorUpdate(ORMModel):
    email: EmailStr | None = None
    password: str | None = Field(default=None, min_length=8, max_length=128)
    first_name: str | None = Field(default=None, min_length=1, max_length=120)
    last_name: str | None = Field(default=None, min_length=1, max_length=120)
    employee_number: str | None = Field(default=None, min_length=2, max_length=50)
    department: str | None = Field(default=None, max_length=150)
    is_active: bool | None = None


class ProfessorRead(ORMModel):
    id: int
    employee_number: str
    department: str | None
    user: UserRead
    created_at: datetime
    updated_at: datetime
