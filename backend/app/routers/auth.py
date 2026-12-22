import mimetypes

from fastapi import APIRouter, Depends
from fastapi.responses import FileResponse
from sqlalchemy.orm import Session

from app.database.connection import get_db
from app.dependencies.authentication import get_access_token_payload, get_current_user
from app.models.user import User
from app.schemas.auth import (
    ChangePasswordRequest,
    LoginRequest,
    LogoutRequest,
    RefreshRequest,
    TokenResponse,
)
from app.schemas.common import Message
from app.schemas.user import UserRead
from app.services.auth_service import AuthService
from app.utils.exceptions import NotFoundError
from app.utils.files import resolve_document

router = APIRouter(prefix="/auth", tags=["Authentication"])


@router.post(
    "/login",
    response_model=TokenResponse,
    summary="Log in",
    description="Authenticate with email and password and receive an access and refresh token pair.",
)
def login(payload: LoginRequest, db: Session = Depends(get_db)) -> TokenResponse:
    return AuthService(db).login(payload.email, payload.password)


@router.post(
    "/refresh",
    response_model=TokenResponse,
    summary="Refresh tokens",
    description="Rotate a valid refresh token and receive a new access and refresh token pair.",
)
def refresh(payload: RefreshRequest, db: Session = Depends(get_db)) -> TokenResponse:
    return AuthService(db).refresh(payload.refresh_token)


@router.post(
    "/logout",
    response_model=Message,
    summary="Log out",
    description="Revoke the current access token and, when supplied, the refresh token.",
)
def logout(
    payload: LogoutRequest | None = None,
    user: User = Depends(get_current_user),
    access_payload: dict = Depends(get_access_token_payload),
    db: Session = Depends(get_db),
) -> Message:
    AuthService(db).logout(
        user,
        access_payload,
        payload.refresh_token if payload else None,
    )
    return Message(detail="Logged out successfully")


@router.get(
    "/me/photo",
    summary="Download the current user's profile photo",
    response_class=FileResponse,
)
def my_photo(user: User = Depends(get_current_user)) -> FileResponse:
    if not user.photo_path:
        raise NotFoundError("This account has no profile photo")
    path = resolve_document(user.photo_path)
    if not path.is_file():
        raise NotFoundError("Profile photo not found")
    media_type = mimetypes.guess_type(path.name)[0] or "application/octet-stream"
    return FileResponse(path, media_type=media_type, filename=path.name)


@router.get(
    "/me",
    response_model=UserRead,
    summary="Get current user",
    description="Return the authenticated user's account information.",
)
def me(user: User = Depends(get_current_user)) -> User:
    return user


@router.post(
    "/change-password",
    response_model=Message,
    summary="Change password",
    description="Change the authenticated user's password. All sessions are revoked.",
)
def change_password(
    payload: ChangePasswordRequest,
    user: User = Depends(get_current_user),
    access_payload: dict = Depends(get_access_token_payload),
    db: Session = Depends(get_db),
) -> Message:
    AuthService(db).change_password(user, payload, access_payload)
    return Message(detail="Password changed successfully. Please log in again.")
