from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker, declarative_base
from sqlalchemy.pool import QueuePool
import os
from dotenv import load_dotenv

load_dotenv()

# Database URL - configured to point to the 'postgres' service in docker-compose
DATABASE_URL = os.getenv(
    "DATABASE_URL",
    "postgresql://admin:securepass123@saudi-genome-db:5432/saudi_genome"
)


# DATABASE_URL = os.environ.get("DATABASE_URL")  # Render provides this
# if not DATABASE_URL:
#     # fallback for local dev
#     DATABASE_URL = "postgresql://admin:securepass123@localhost:5432/saudi_genome"

engine = create_engine(
    DATABASE_URL,
    poolclass=QueuePool,
    pool_size=10,
    max_overflow=20,
    pool_pre_ping=True,
    pool_recycle=300,
)

SessionLocal = sessionmaker(
    autocommit=False,
    autoflush=False,
    bind=engine
)

Base = declarative_base()

def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()