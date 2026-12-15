from fastapi import APIRouter, Depends

from app.dependencies.authorization import get_current_student
from app.models.student import Student
from app.schemas.student import StudentRead

router = APIRouter(prefix="/students", tags=["Students"])


@router.get(
    "/me",
    response_model=StudentRead,
    summary="Get my student profile",
    description="Return the authenticated student's own profile. Account management is handled by administrators.",
)
def my_profile(student: Student = Depends(get_current_student)) -> Student:
    return student
