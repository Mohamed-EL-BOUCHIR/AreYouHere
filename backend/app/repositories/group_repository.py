from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.models.academic_group import AcademicGroup


class GroupRepository:
    def __init__(self, db: Session):
        self.db = db

    def get_by_id(self, group_id: int) -> AcademicGroup | None:
        return self.db.get(AcademicGroup, group_id)

    def get_by_name(self, name: str) -> AcademicGroup | None:
        stmt = select(AcademicGroup).where(
            func.lower(AcademicGroup.name) == name.lower()
        )
        return self.db.execute(stmt).scalar_one_or_none()

    def list_groups(self) -> list[AcademicGroup]:
        stmt = select(AcademicGroup).order_by(AcademicGroup.name)
        return list(self.db.execute(stmt).scalars().all())

    def create(self, group: AcademicGroup) -> AcademicGroup:
        self.db.add(group)
        self.db.flush()
        return group

    def delete(self, group: AcademicGroup) -> None:
        self.db.delete(group)
        self.db.flush()

    def count_students(self, group_id: int) -> int:
        from app.models.student import Student

        stmt = (
            select(func.count())
            .select_from(Student)
            .where(Student.academic_group_id == group_id)
        )
        return self.db.execute(stmt).scalar_one()

    def detach_students(self, group_id: int) -> None:
        from app.models.student import Student

        stmt = select(Student).where(Student.academic_group_id == group_id)
        for student in self.db.execute(stmt).scalars().all():
            student.academic_group_id = None
        self.db.flush()
