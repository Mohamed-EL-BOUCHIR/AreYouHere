from functools import lru_cache
from pathlib import Path

from pydantic import model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

BASE_DIR = Path(__file__).resolve().parent.parent.parent
DEFAULT_SECRET = "development-secret-key-change-me-in-production-0123456789"


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=BASE_DIR / ".env",
        env_file_encoding="utf-8",
        case_sensitive=False,
        extra="ignore",
    )

    PROJECT_NAME: str = "Student Attendance Management API"
    VERSION: str = "1.0.0"
    API_V1_PREFIX: str = "/api/v1"
    ENVIRONMENT: str = "development"
    DEBUG: bool = False
    LOG_LEVEL: str = "INFO"

    DATABASE_URL: str = (
        "postgresql+psycopg://attendance:attendance@localhost:5432/attendance"
    )
    DATABASE_ECHO: bool = False

    SECRET_KEY: str = DEFAULT_SECRET
    JWT_ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 30
    REFRESH_TOKEN_EXPIRE_DAYS: int = 7

    CORS_ORIGINS: str = "http://localhost:3000,http://localhost:5173"
    MAX_UPLOAD_SIZE: int = 5 * 1024 * 1024
    MAX_PHOTO_SIZE: int = 5 * 1024 * 1024
    UPLOAD_DIR: str = "storage"
    ALLOWED_UPLOAD_TYPES: str = "application/pdf,image/jpeg,image/png"
    PUBLIC_URL: str | None = None

    AI_INTEGRATION_ENABLED: bool = False
    AI_INTEGRATION_API_KEY: str | None = None
    AI_MODELS_DIR: str = "app/ai/models"
    AI_VIDEO_MAX_SIZE: int = 50 * 1024 * 1024
    AI_TARGET_FPS: int = 2
    AI_DETECTION_THRESHOLD: float = 0.8
    AI_RECOGNITION_THRESHOLD: float = 0.363
    AI_RECOGNITION_MARGIN: float = 0.05

    ADMIN_EMAIL: str | None = None
    ADMIN_PASSWORD: str | None = None
    ADMIN_FULL_NAME: str = "System Administrator"

    @property
    def cors_origins(self) -> list[str]:
        return [origin.strip() for origin in self.CORS_ORIGINS.split(",") if origin.strip()]

    @property
    def allowed_upload_types(self) -> set[str]:
        return {
            item.strip()
            for item in self.ALLOWED_UPLOAD_TYPES.split(",")
            if item.strip()
        }

    @property
    def upload_path(self) -> Path:
        path = Path(self.UPLOAD_DIR)
        if not path.is_absolute():
            path = BASE_DIR / path
        return path

    @property
    def ai_models_path(self) -> Path:
        path = Path(self.AI_MODELS_DIR)
        if not path.is_absolute():
            path = BASE_DIR / path
        return path

    @model_validator(mode="after")
    def validate_secret(self) -> "Settings":
        if self.ENVIRONMENT.lower() == "production" and self.SECRET_KEY == DEFAULT_SECRET:
            raise ValueError("SECRET_KEY must be changed in production")
        if self.ENVIRONMENT.lower() == "production" and len(self.SECRET_KEY) < 32:
            raise ValueError("SECRET_KEY must be at least 32 characters in production")
        return self

    @model_validator(mode="after")
    def validate_ai(self) -> "Settings":
        if self.AI_INTEGRATION_ENABLED and not self.AI_INTEGRATION_API_KEY:
            raise ValueError(
                "AI_INTEGRATION_API_KEY is required when AI_INTEGRATION_ENABLED is true"
            )
        return self


@lru_cache
def get_settings() -> Settings:
    return Settings()


settings = get_settings()
