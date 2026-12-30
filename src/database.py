import os
from dotenv import load_dotenv
from sqlalchemy import create_engine, text
from sqlalchemy.engine import make_url


def get_engine():
    """Create a SQLAlchemy engine for PostgreSQL."""

    load_dotenv()

    database_url = os.environ["DATABASE_URL"]

    url = make_url(database_url).set(
        drivername="postgresql+psycopg"
    )

    engine = create_engine(url)

    return engine