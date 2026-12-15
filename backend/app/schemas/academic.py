from datetime import datetime

from pydantic import Field

from app.schemas.common import ORMModel


class GroupCreate(ORMModel):
    name: str = Field(min_length=2, max_length=120)
    description: str | None = Field(default=None, max_length=500)


class GroupUpdate(ORMModel):
    name: str | None = Field(default=None, min_length=2, max_length=120)
    description: str | None = Field(default=None, max_length=500)


class GroupRead(ORMModel):
    id: int
    name: str
    description: str | None
    created_at: datetime
    updated_at: datetime


class EnrollmentCreate(ORMModel):
    student_id: int


class EnrollmentRead(ORMModel):
    id: int
    student_id: int
    course_id: int
    enrolled_at: datetime
