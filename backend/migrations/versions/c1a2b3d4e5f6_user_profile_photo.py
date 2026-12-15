"""user profile names and photo

Revision ID: c1a2b3d4e5f6
Revises: be1039a63582
Create Date: 2026-12-14 00:00:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


revision: str = 'c1a2b3d4e5f6'
down_revision: Union[str, None] = 'be1039a63582'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def _split_name(full_name: str | None) -> tuple[str, str]:
    value = (full_name or "").strip()
    if not value:
        return "User", ""
    first, _, last = value.partition(" ")
    return first or "User", last


def upgrade() -> None:
    op.add_column('users', sa.Column('first_name', sa.String(length=120), nullable=True))
    op.add_column('users', sa.Column('last_name', sa.String(length=120), nullable=True))
    op.add_column('users', sa.Column('photo_path', sa.String(length=500), nullable=True))

    bind = op.get_bind()
    rows = bind.execute(sa.text("SELECT id, full_name FROM users")).fetchall()
    for row in rows:
        first_name, last_name = _split_name(row.full_name)
        bind.execute(
            sa.text(
                "UPDATE users SET first_name = :first_name, last_name = :last_name "
                "WHERE id = :user_id"
            ),
            {"first_name": first_name, "last_name": last_name, "user_id": row.id},
        )

    with op.batch_alter_table('users') as batch_op:
        batch_op.alter_column(
            'first_name', existing_type=sa.String(length=120), nullable=False
        )
        batch_op.alter_column(
            'last_name', existing_type=sa.String(length=120), nullable=False
        )
        batch_op.drop_column('full_name')


def downgrade() -> None:
    with op.batch_alter_table('users') as batch_op:
        batch_op.add_column(sa.Column('full_name', sa.String(length=255), nullable=True))

    bind = op.get_bind()
    bind.execute(
        sa.text(
            "UPDATE users SET full_name = TRIM("
            "COALESCE(first_name, '') || ' ' || COALESCE(last_name, ''))"
        )
    )

    with op.batch_alter_table('users') as batch_op:
        batch_op.alter_column(
            'full_name', existing_type=sa.String(length=255), nullable=False
        )
        batch_op.drop_column('first_name')
        batch_op.drop_column('last_name')
        batch_op.drop_column('photo_path')
