# DOUANE GUINÉE PRO

Application professionnelle d'assistance douanière pour la République de Guinée : bibliothèque juridique, nomenclature, fiscalité, calculateur, procédures, formation et assistant intelligent, sur Android, iOS, Windows et Web, utilisable hors connexion.

**Application non officielle.** Les textes sont reproduits pour faciliter leur consultation ; seule la version publiée au Journal officiel de la République de Guinée fait foi. Les calculs sont des estimations, pas des liquidations.

## État

Phase 0 (audit) terminée. Phase 1 en cours : backend terminé et testé (37 tests, couverture 96 %), client Flutter en attente du dépôt GitHub. Voir :

- `docs/AUDIT_PHASE0.md` : rapport d'audit ;
- `ROADMAP.md` : phases et prérequis ;
- `PROGRESS.md` : rapport de chaque phase ;
- `DATA_SOURCES.md` : documents disponibles et manquants ;
- `docs/TRACEABILITY.md` : exigence par exigence ;
- `ARCHITECTURE.md`, `DATABASE_SCHEMA.md`, `SECURITY.md`, `TEST_PLAN.md`.

La version précédente, consultable et installable, est conservée dans `legacy/v1-douanes-gn/`.

## Contrôle des données

```bash
pip install pymupdf
python3 -I scripts/validation/controle_donnees_juridiques.py .
```

## Backend

```bash
cd backend
pip install -r requirements.txt pytest pytest-cov httpx
python -m pytest --cov=app          # PostgreSQL 16 requis (grappe temporaire créée par les tests)
```

Pile complète (Docker) : copier `.env.example` en `.env`, le remplir, puis `docker compose up -d --build`.
