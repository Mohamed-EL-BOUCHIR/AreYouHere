from fastapi import APIRouter, Depends

from app.dependencies.authorization import get_current_professor
from app.models.professor import Professor
from app.schemas.professor import ProfessorRead

router = APIRouter(prefix="/professors", tags=["Professors"])


@router.get(
    "/me",
    response_model=ProfessorRead,
    summary="Get my professor profile",
    description="Return the authenticated professor's own profile. Account management is handled by administrators.",
)
def my_profile(professor: Professor = Depends(get_current_professor)) -> Professor:
    return professor
