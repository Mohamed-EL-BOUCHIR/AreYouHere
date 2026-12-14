import logging
from datetime import datetime, timezone

from sqlalchemy.orm import Session

from app.core.security import (
    create_access_token,
    create_refresh_token,
    decode_token,
    hash_password,
    password_needs_rehash,
    token_expiry,
    verify_password,
)
from app.models.user import User
from app.repositories.token_repository import TokenRepository
from app.repositories.user_repository import UserRepository
from app.schemas.auth import ChangePasswordRequest, TokenResponse
from app.utils.exceptions import AppError, BadRequestError, UnauthorizedError

logger = logging.getLogger("app.security")


class AuthService:
    def __init__(self, db: Session):
        self.db = db
        self.users = UserRepository(db)
        self.tokens = TokenRepository(db)

    def authenticate(self, email: str, password: str) -> User:
        user = self.users.get_by_email(email)
        if user is None or not verify_password(password, user.hashed_password):
            logger.warning("authentication_failed")
            raise UnauthorizedError("Invalid email or password")
        if not user.is_active:
            logger.warning("authentication_inactive_user user_id=%s", user.id)
            raise UnauthorizedError("Account is inactive")
        if password_needs_rehash(user.hashed_password):
            user.hashed_password = hash_password(password)
        user.last_login_at = datetime.now(timezone.utc)
        self.db.commit()
        logger.info("authentication_success user_id=%s", user.id)
        return user

    def _build_tokens(self, user: User) -> tuple[TokenResponse, dict]:
        access_token, access_payload = create_access_token(user.id, user.role)
        refresh_token, refresh_payload = create_refresh_token(user.id, user.role)
        expires_in = int(access_payload["exp"] - access_payload["iat"])
        response = TokenResponse(
            access_token=access_token,
            refresh_token=refresh_token,
            expires_in=expires_in,
        )
        return response, refresh_payload

    def login(self, email: str, password: str) -> TokenResponse:
        user = self.authenticate(email, password)
        response, refresh_payload = self._build_tokens(user)
        self.tokens.create_refresh_token(
            jti=refresh_payload["jti"],
            user_id=user.id,
            expires_at=token_expiry(refresh_payload),
        )
        self.db.commit()
        return response

    def refresh(self, refresh_token: str) -> TokenResponse:
        payload = decode_token(refresh_token)
        if payload.get("type") != "refresh":
            raise UnauthorizedError("Invalid token type")
        jti = payload.get("jti")
        stored = self.tokens.get_refresh_token(jti) if jti else None
        if stored is None or stored.revoked:
            raise UnauthorizedError("Refresh token has been revoked")
        try:
            user_id = int(payload["sub"])
        except (KeyError, TypeError, ValueError) as exc:
            raise UnauthorizedError("Invalid token subject") from exc
        if stored.user_id != user_id:
            raise UnauthorizedError("Invalid refresh token")
        user = self.users.get_by_id(user_id)
        if user is None or not user.is_active:
            raise UnauthorizedError("Account is inactive")

        response, new_refresh_payload = self._build_tokens(user)
        self.tokens.revoke_refresh_token(
            stored, replaced_by_jti=new_refresh_payload["jti"]
        )
        self.tokens.create_refresh_token(
            jti=new_refresh_payload["jti"],
            user_id=user.id,
            expires_at=token_expiry(new_refresh_payload),
        )
        self.db.commit()
        return response

    def logout(
        self,
        user: User,
        access_payload: dict,
        refresh_token: str | None = None,
    ) -> None:
        if refresh_token:
            try:
                refresh_payload = decode_token(refresh_token)
                if (
                    refresh_payload.get("type") == "refresh"
                    and str(refresh_payload.get("sub")) == str(user.id)
                ):
                    jti = refresh_payload.get("jti")
                    stored = self.tokens.get_refresh_token(jti) if jti else None
                    if stored is not None and not stored.revoked:
                        self.tokens.revoke_refresh_token(stored)
            except AppError:
                pass

        self.tokens.revoke_access_token(
            jti=access_payload["jti"],
            user_id=user.id,
            expires_at=token_expiry(access_payload),
        )
        self.db.commit()
        logger.info("logout user_id=%s", user.id)

    def change_password(
        self,
        user: User,
        request: ChangePasswordRequest,
        access_payload: dict,
    ) -> None:
        if not verify_password(request.current_password, user.hashed_password):
            raise BadRequestError("Current password is incorrect")
        if request.current_password == request.new_password:
            raise BadRequestError("New password must be different from current password")
        user.hashed_password = hash_password(request.new_password)
        self.tokens.revoke_all_user_tokens(user.id)
        self.tokens.revoke_access_token(
            jti=access_payload["jti"],
            user_id=user.id,
            expires_at=token_expiry(access_payload),
        )
        self.db.commit()
        logger.info("password_changed user_id=%s", user.id)
