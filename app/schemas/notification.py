from datetime import datetime

from app.models.enums import NotificationType
from app.schemas.common import ORMModel


class NotificationRead(ORMModel):
    id: int
    title: str
    message: str
    type: NotificationType
    is_read: bool
    read_at: datetime | None
    related_id: int | None
    created_at: datetime


class UnreadCount(ORMModel):
    unread_count: int
