from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker

from app.models import Base

# SQLite : la base est un simple fichier "factures.db" (ignoré par Git)
DATABASE_URL = "sqlite:///./factures.db"

engine = create_engine(DATABASE_URL, connect_args={"check_same_thread": False})
SessionLocal = sessionmaker(bind=engine, autoflush=False)


def creer_tables() -> None:
    """Crée toutes les tables décrites dans models.py (si elles n'existent pas)."""
    Base.metadata.create_all(bind=engine)


def get_db():
    """Session de base de données, à injecter dans les routes FastAPI."""
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
