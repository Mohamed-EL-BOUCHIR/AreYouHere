import logging
import uuid
from dataclasses import dataclass
from pathlib import Path

from fastapi import UploadFile

from app.core.config import settings
from app.models.enums import Role
from app.utils.exceptions import (
    AppError,
    BadRequestError,
    PayloadTooLargeError,
    UnsupportedMediaTypeError,
)

logger = logging.getLogger("app.files")

SIGNATURES: dict[str, tuple[bytes, str]] = {
    "application/pdf": (b"%PDF-", ".pdf"),
    "image/jpeg": (b"\xff\xd8\xff", ".jpg"),
    "image/png": (b"\x89PNG\r\n\x1a\n", ".png"),
}

PHOTO_SIGNATURES: dict[str, tuple[tuple[bytes, ...], tuple[bytes, ...], str]] = {
    "image/jpeg": ((b"\xff\xd8\xff",), (b"\xff\xd9",), ".jpg"),
    "image/png": ((b"\x89PNG\r\n\x1a\n",), (b"IEND",), ".png"),
}

PHOTO_SUBDIRS = {
    Role.STUDENT: "users/students",
    Role.PROFESSOR: "users/professors",
}


@dataclass(frozen=True)
class StoredDocument:
    relative_path: str
    filename: str
    content_type: str


async def read_upload_limited(upload: UploadFile, max_size: int) -> bytes:
    chunks: list[bytes] = []
    total = 0
    while True:
        chunk = await upload.read(1024 * 1024)
        if not chunk:
            break
        total += len(chunk)
        if total > max_size:
            raise PayloadTooLargeError(
                f"File exceeds the maximum size of {max_size} bytes"
            )
        chunks.append(chunk)
    return b"".join(chunks)


def _detect_type(data: bytes) -> str:
    for content_type, (signature, _) in SIGNATURES.items():
        if data.startswith(signature):
            return content_type
    raise UnsupportedMediaTypeError("Only PDF, JPEG and PNG files are allowed")


def save_document(
    data: bytes,
    *,
    original_filename: str | None,
    subdir: str = "justifications",
) -> StoredDocument:
    if not data:
        raise BadRequestError("Uploaded file is empty")
    if len(data) > settings.MAX_UPLOAD_SIZE:
        raise PayloadTooLargeError(
            f"File exceeds the maximum size of {settings.MAX_UPLOAD_SIZE} bytes"
        )
    content_type = _detect_type(data)
    if content_type not in settings.allowed_upload_types:
        raise UnsupportedMediaTypeError("This file type is not allowed")
    extension = SIGNATURES[content_type][1]
    safe_name = Path(original_filename).name if original_filename else "document"
    safe_name = safe_name.replace("\x00", "")[:255] or "document"

    directory = settings.upload_path / subdir
    directory.mkdir(parents=True, exist_ok=True)
    stored_name = f"{uuid.uuid4().hex}{extension}"
    target = directory / stored_name
    with target.open("xb") as handle:
        handle.write(data)
    return StoredDocument(
        relative_path=f"{subdir}/{stored_name}",
        filename=safe_name,
        content_type=content_type,
    )


def _detect_photo_type(data: bytes) -> str:
    for content_type, (prefixes, suffixes, _) in PHOTO_SIGNATURES.items():
        if not any(data.startswith(prefix) for prefix in prefixes):
            continue
        if any(suffix in data[-64:] for suffix in suffixes):
            return content_type
    raise UnsupportedMediaTypeError("Only JPEG, JPG and PNG images are allowed")


def save_user_photo(
    data: bytes,
    *,
    role: Role,
    original_filename: str | None = None,
) -> StoredDocument:
    if role not in PHOTO_SUBDIRS:
        raise BadRequestError("Accounts of this role cannot have a profile photo")
    if not data:
        raise BadRequestError("Uploaded photo is empty")
    if len(data) > settings.MAX_PHOTO_SIZE:
        raise PayloadTooLargeError(
            f"Photo exceeds the maximum size of {settings.MAX_PHOTO_SIZE} bytes"
        )
    content_type = _detect_photo_type(data)
    extension = PHOTO_SIGNATURES[content_type][2]

    directory = settings.upload_path / PHOTO_SUBDIRS[role]
    directory.mkdir(parents=True, exist_ok=True)
    stored_name = f"{uuid.uuid4().hex}{extension}"
    target = directory / stored_name
    with target.open("xb") as handle:
        handle.write(data)
    safe_name = Path(original_filename).name if original_filename else stored_name
    safe_name = safe_name.replace("\x00", "")[:255] or stored_name
    return StoredDocument(
        relative_path=f"{PHOTO_SUBDIRS[role]}/{stored_name}",
        filename=safe_name,
        content_type=content_type,
    )


def resolve_document(relative_path: str) -> Path:
    upload_root = settings.upload_path.resolve()
    target = (upload_root / relative_path).resolve()
    if upload_root not in target.parents:
        raise BadRequestError("Invalid document path")
    return target


def delete_document(relative_path: str | None) -> None:
    if not relative_path:
        return
    try:
        path = resolve_document(relative_path)
        if path.is_file():
            path.unlink()
    except (OSError, ValueError, AppError):
        logger.warning("document_delete_failed path=%s", relative_path)
