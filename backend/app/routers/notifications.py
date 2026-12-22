from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from app.database.connection import get_db
from app.dependencies.authentication import get_current_user
from app.models.notification import Notification
from app.models.user import User
from app.schemas.common import Message, Page
from app.schemas.notification import NotificationRead, UnreadCount
from app.services.notification_service import NotificationService
from app.utils.pagination import PageParams

router = APIRouter(prefix="/notifications", tags=["Notifications"])


def _page(
    items: list[Notification], total: int, page: PageParams
) -> Page[NotificationRead]:
    return Page[NotificationRead].create(
        [NotificationRead.model_validate(item) for item in items],
        total,
        page.page,
        page.size,
    )


@router.get("", response_model=Page[NotificationRead], summary="List my notifications")
def list_notifications(
    unread_only: bool = Query(default=False),
    page: PageParams = Depends(),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> Page[NotificationRead]:
    items, total = NotificationService(db).list_notifications(
        user.id, unread_only=unread_only, offset=page.offset, limit=page.limit
    )
    return _page(items, total, page)


@router.get(
    "/unread",
    response_model=Page[NotificationRead],
    summary="List my unread notifications",
)
def unread_notifications(
    page: PageParams = Depends(),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> Page[NotificationRead]:
    items, total = NotificationService(db).list_notifications(
        user.id, unread_only=True, offset=page.offset, limit=page.limit
    )
    return _page(items, total, page)


@router.get(
    "/unread/count",
    response_model=UnreadCount,
    summary="Count my unread notifications",
)
def unread_count(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> UnreadCount:
    return UnreadCount(unread_count=NotificationService(db).unread_count(user.id))


@router.patch(
    "/read-all",
    response_model=Message,
    summary="Mark all my notifications as read",
)
def read_all(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> Message:
    updated = NotificationService(db).mark_all_read(user.id)
    return Message(detail=f"{updated} notifications marked as read")


@router.patch(
    "/{notification_id}/read",
    response_model=NotificationRead,
    summary="Mark a notification as read",
)
def mark_read(
    notification_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> Notification:
    return NotificationService(db).mark_read(user.id, notification_id)


@router.delete(
    "/{notification_id}",
    response_model=Message,
    summary="Delete a notification",
)
def delete_notification(
    notification_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> Message:
    NotificationService(db).delete(user.id, notification_id)
    return Message(detail="Notification deleted successfully")
