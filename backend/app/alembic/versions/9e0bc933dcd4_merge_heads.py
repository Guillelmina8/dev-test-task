"""merge_heads

Revision ID: 9e0bc933dcd4
Revises: 1a31ce608336, fe56fa70289e
Create Date: 2026-05-04 11:15:15.256883

"""
from alembic import op
import sqlalchemy as sa
import sqlmodel.sql.sqltypes


# revision identifiers, used by Alembic.
revision = '9e0bc933dcd4'
down_revision = ('1a31ce608336', 'fe56fa70289e')
branch_labels = None
depends_on = None


def upgrade():
    pass


def downgrade():
    pass
