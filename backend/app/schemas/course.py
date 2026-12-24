from datetime import datetime

from pydantic import Field

from app.schemas.common import ORMModel


class CourseCreate(ORMModel):
    code: str = Field(min_length=2, max_length=30, examples=["CS101"])
    name: str = Field(min_length=2, max_length=200, examples=["Introduction to Computer Science"])
    description: str | None = Field(default=None, max_length=1000)
    credits: int = Field(default=0, ge=0, le=60)
    is_active: bool = True
    professor_id: int | None = Field(
        default=None,
        gt=0,
        description="Administrators may assign any professor.",
    )
    academic_group_id: int | None = Field(
        default=None,
        gt=0,
        description="Single filière (academic group) attending this module.",
    )


class CourseUpdate(ORMModel):
    code: str | None = Field(default=None, min_length=2, max_length=30)
    name: str | None = Field(default=None, min_length=2, max_length=200)
    description: str | None = Field(default=None, max_length=1000)
    credits: int | None = Field(default=None, ge=0, le=60)
    is_active: bool | None = None
    professor_id: int | None = Field(
        default=None,
        gt=0,
        description="Administrators only.",
    )
    academic_group_id: int | None = Field(
        default=None,
        gt=0,
        description="Single filière (academic group) attending this module.",
    )


class ProfessorAssignment(ORMModel):
    professor_id: int | None


class CourseRead(ORMModel):
    id: int
    code: str
    name: str
    description: str | None
    credits: int
    is_active: bool
    professor_id: int | None
    professor_name: str | None
    academic_group_id: int | None = None
    academic_group_name: str | None = None
    created_at: datetime
    updated_at: datetime
