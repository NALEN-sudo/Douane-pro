# Image de l'API DOUANE GUINÉE PRO. Contexte de construction : racine du dépôt.
#   docker build -f infrastructure/docker/backend.Dockerfile -t douane-guinee-pro-api .
FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1 PIP_NO_CACHE_DIR=1
RUN useradd --create-home --uid 10001 app

WORKDIR /srv/backend
COPY backend/requirements.txt ./
RUN pip install -r requirements.txt

# Code, migrations, données extraites, texte des pages et documents sources avec leur registre
# (pour l'import et la vérification d'empreinte)
COPY backend/app ./app
COPY backend/migrations ./migrations
COPY backend/alembic.ini ./
COPY data/extracted /srv/data/extracted
COPY data/raw/texte /srv/data/raw/texte
COPY documents/official /srv/documents/official
COPY documents/sources /srv/documents/sources

USER app
EXPOSE 8000
HEALTHCHECK --interval=30s --timeout=5s --retries=3 \
  CMD python -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/api/v1/health', timeout=4)"
CMD ["sh", "-c", "python -m app.cli migrate && exec uvicorn app.main:create_app --factory --host 0.0.0.0 --port 8000 --proxy-headers --forwarded-allow-ips='*'"]
