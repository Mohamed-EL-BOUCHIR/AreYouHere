from datetime import date, datetime, timezone
from typing import Protocol

from sqlalchemy.orm import Session

from app.models.enums import AttendanceStatus, NotificationType
from app.models.notification import Notification
from app.repositories.notification_repository import NotificationRepository
from app.utils.exceptions import NotFoundError

ATTENDANCE_TYPES = {
    AttendanceStatus.PRESENT: NotificationType.ATTENDANCE_PRESENT,
    AttendanceStatus.ABSENT: NotificationType.ATTENDANCE_ABSENT,
    AttendanceStatus.LATE: NotificationType.ATTENDANCE_LATE,
}

ATTENDANCE_LABELS = {
    AttendanceStatus.PRESENT: "present",
    AttendanceStatus.ABSENT: "absent",
    AttendanceStatus.LATE: "late",
}


class NotificationPublisher(Protocol):
    def publish(self, notification: Notification) -> None: ...


class NullNotificationPublisher:
    def publish(self, notification: Notification) -> None:
        return None


class NotificationService:
    def __init__(
        self, db: Session, publisher: NotificationPublisher | None = None
    ):
        self.db = db
        self.notifications = NotificationRepository(db)
        self.publisher = publisher or NullNotificationPublisher()

    def create(
        self,
        user_id: int,
        *,
        title: str,
        message: str,
        notification_type: NotificationType,
        related_id: int | None = None,
    ) -> Notification:
        notification = Notification(
            user_id=user_id,
            title=title,
            message=message,
            type=notification_type,
            related_id=related_id,
        )
        created = self.notifications.create(notification)
        self.publisher.publish(created)
        return created

    def notify_attendance(
        self,
        user_id: int,
        *,
        status: AttendanceStatus,
        course_code: str,
        session_date: date,
        record_id: int,
    ) -> Notification:
        label = ATTENDANCE_LABELS[status]
        return self.create(
            user_id,
            title=f"Attendance marked {label}",
            message=(
                f"You were marked {label.upper()} in {course_code} "
                f"for the session on {session_date.isoformat()}."
            ),
            notification_type=ATTENDANCE_TYPES[status],
            related_id=record_id,
        )

    def list_notifications(
        self,
        user_id: int,
        *,
        unread_only: bool = False,
        offset: int = 0,
        limit: int = 20,
    ) -> tuple[list[Notification], int]:
        return self.notifications.list_for_user(
            user_id, unread_only=unread_only, offset=offset, limit=limit
        )

    def unread_count(self, user_id: int) -> int:
        return self.notifications.unread_count(user_id)

    def _owned(self, user_id: int, notification_id: int) -> Notification:
        notification = self.notifications.get_by_id(notification_id)
        if notification is None or notification.user_id != user_id:
            raise NotFoundError("Notification not found")
        return notification

    def mark_read(self, user_id: int, notification_id: int) -> Notification:
        notification = self._owned(user_id, notification_id)
        if not notification.is_read:
            notification.is_read = True
            notification.read_at = datetime.now(timezone.utc)
            self.db.commit()
            self.db.refresh(notification)
        return notification

    def mark_all_read(self, user_id: int) -> int:
        updated = self.notifications.mark_all_read(user_id)
        self.db.commit()
        return updated

    def delete(self, user_id: int, notification_id: int) -> None:
        notification = self._owned(user_id, notification_id)
        self.notifications.delete(notification)
        self.db.commit()
