from datetime import datetime

from pydantic import EmailStr, Field

from app.models.enums import Role
from app.schemas.common import ORMModel


class UserRead(ORMModel):
    id: int
    email: EmailStr
    first_name: str
    last_name: str
    full_name: str
    photo_path: str | None
    role: Role
    is_active: bool
    last_login_at: datetime | None
    created_at: datetime
    updated_at: datetime


class UserUpdate(ORMModel):
    first_name: str | None = Field(default=None, min_length=1, max_length=120)
    last_name: str | None = Field(default=None, min_length=1, max_length=120)
    email: EmailStr | None = None
    is_active: bool | None = None
    password: str | None = Field(default=None, min_length=8, max_length=128)
