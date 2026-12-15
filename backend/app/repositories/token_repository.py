from datetime import datetime, timezone

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.token import RefreshToken, RevokedAccessToken


class TokenRepository:
    def __init__(self, db: Session):
        self.db = db

    def get_refresh_token(self, jti: str) -> RefreshToken | None:
        stmt = select(RefreshToken).where(RefreshToken.jti == jti)
        return self.db.execute(stmt).scalar_one_or_none()

    def create_refresh_token(
        self,
        *,
        jti: str,
        user_id: int,
        expires_at: datetime,
    ) -> RefreshToken:
        token = RefreshToken(jti=jti, user_id=user_id, expires_at=expires_at)
        self.db.add(token)
        self.db.flush()
        return token

    def revoke_refresh_token(
        self, token: RefreshToken, *, replaced_by_jti: str | None = None
    ) -> None:
        token.revoked = True
        token.revoked_at = datetime.now(timezone.utc)
        if replaced_by_jti:
            token.replaced_by_jti = replaced_by_jti
        self.db.flush()

    def is_access_token_revoked(self, jti: str) -> bool:
        stmt = select(RevokedAccessToken.id).where(RevokedAccessToken.jti == jti)
        return self.db.execute(stmt).scalar_one_or_none() is not None

    def revoke_access_token(self, *, jti: str, user_id: int, expires_at: datetime) -> None:
        if self.is_access_token_revoked(jti):
            return
        self.db.add(
            RevokedAccessToken(jti=jti, user_id=user_id, expires_at=expires_at)
        )
        self.db.flush()

    def revoke_all_user_tokens(self, user_id: int) -> None:
        stmt = select(RefreshToken).where(
            RefreshToken.user_id == user_id, RefreshToken.revoked.is_(False)
        )
        now = datetime.now(timezone.utc)
        for token in self.db.execute(stmt).scalars().all():
            token.revoked = True
            token.revoked_at = now
        self.db.flush()
