FROM python:3.11-slim

ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
WORKDIR /srv/app

COPY requirements.txt .
RUN pip install --no-cache-dir --default-timeout=120 --retries 10 -r requirements.txt

COPY app ./app
COPY frontend ./frontend
COPY static ./static
COPY scripts ./scripts
COPY docker/entrypoint.sh ./docker/entrypoint.sh

# Compte sans privilèges : l'application ne tourne pas en root
RUN useradd --create-home appuser
USER appuser

EXPOSE 8000
CMD ["sh", "docker/entrypoint.sh"]
