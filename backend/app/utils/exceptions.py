class AppError(Exception):
    status_code: int = 400
    detail: str = "Bad request"

    def __init__(self, detail: str | None = None, headers: dict[str, str] | None = None):
        self.detail = detail or self.detail
        self.headers = headers
        super().__init__(self.detail)


class BadRequestError(AppError):
    status_code = 400
    detail = "Bad request"


class UnauthorizedError(AppError):
    status_code = 401
    detail = "Authentication required"

    def __init__(self, detail: str | None = None, headers: dict[str, str] | None = None):
        super().__init__(detail, headers or {"WWW-Authenticate": "Bearer"})


class ForbiddenError(AppError):
    status_code = 403
    detail = "You do not have permission to perform this action"


class NotFoundError(AppError):
    status_code = 404
    detail = "Resource not found"


class ConflictError(AppError):
    status_code = 409
    detail = "Resource conflict"


class PayloadTooLargeError(AppError):
    status_code = 413
    detail = "Uploaded file is too large"


class UnsupportedMediaTypeError(AppError):
    status_code = 415
    detail = "Unsupported file type"


class UnprocessableEntityError(AppError):
    status_code = 422
    detail = "Unable to process the request"


class AIServiceDisabledError(AppError):
    status_code = 503
    detail = "AI integration is disabled"


class AIServiceUnavailableError(AppError):
    status_code = 503
    detail = "AI service is unavailable"
