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

if __name__ == "__main__":

    engine = get_engine()

    with engine.connect() as connection:

        query = text("""
            SELECT
                current_database() AS database_name,
                current_user AS username,
                version() AS postgres_version;
        """)

        result = connection.execute(query)

        print(result.mappings().one())