"""add academic_group_id to courses

Revision ID: e3f4a5b6c7d8
Revises: d2e3f4a5b6c7
Create Date: 2026-12-24 11:45:00.000000
"""
from typing import Sequence, Union

import sqlalchemy as sa
from alembic import op

revision: str = "e3f4a5b6c7d8"
down_revision: Union[str, None] = "d2e3f4a5b6c7"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column(
        "courses",
        sa.Column("academic_group_id", sa.Integer(), nullable=True),
    )
    op.create_index(
        "ix_courses_academic_group_id",
        "courses",
        ["academic_group_id"],
        unique=False,
    )
    op.create_foreign_key(
        "fk_courses_academic_group_id",
        "courses",
        "academic_groups",
        ["academic_group_id"],
        ["id"],
        ondelete="SET NULL",
    )
    op.execute(
        """
        UPDATE courses
        SET academic_group_id = sub.academic_group_id
        FROM (
            SELECT DISTINCT ON (e.course_id) e.course_id, s.academic_group_id
            FROM enrollments e
            JOIN students s ON s.id = e.student_id
            WHERE s.academic_group_id IS NOT NULL
            ORDER BY e.course_id, e.id
        ) AS sub
        WHERE courses.id = sub.course_id AND courses.academic_group_id IS NULL
        """
    )


def downgrade() -> None:
    op.drop_constraint("fk_courses_academic_group_id", "courses", type_="foreignkey")
    op.drop_index("ix_courses_academic_group_id", table_name="courses")
    op.drop_column("courses", "academic_group_id")
