FROM python:3.11-slim

ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
WORKDIR /srv/app

# Client PostgreSQL (psql) : sert à installer la base au premier démarrage
RUN apt-get update \
    && apt-get install -y --no-install-recommends postgresql-client \
    && rm -rf /var/lib/apt/lists/*

COPY requirements.txt .
RUN pip install --no-cache-dir --default-timeout=120 --retries 10 -r requirements.txt

COPY app ./app
COPY frontend ./frontend
COPY static ./static
COPY scripts ./scripts
COPY sql ./sql
COPY docker ./docker

# Compte sans privilèges : l'application ne tourne pas en root
RUN useradd --create-home appuser
USER appuser

EXPOSE 8000
CMD ["sh", "docker/entrypoint.sh"]
