# DOUANE GUINÉE PRO

Application professionnelle d'assistance douanière pour la République de Guinée : bibliothèque juridique, nomenclature, fiscalité, calculateur, procédures, formation et assistant intelligent, sur Android, iOS, Windows et Web, utilisable hors connexion.

**Application non officielle.** Les textes sont reproduits pour faciliter leur consultation ; seule la version publiée au Journal officiel de la République de Guinée fait foi. Les calculs sont des estimations, pas des liquidations.

## État

Phases 0 à 3 terminées : audit, backend (93 tests, couverture 96 %), sources officielles et tarif, client Flutter hors connexion (version 0.7.1, Android, iOS, Windows et Web), notes circulaires datées et calculateur des droits et taxes (estimations « non validées » en attente de cas de référence réels). Voir :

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

## Auteur et droits

© 2026 NALEN KEITA. Tous droits réservés sur l'application (code, conception, présentation, organisation des données).
Contact : +224 622 26 02 00.

Les textes officiels reproduits restent régis par leur propre statut ; les polices (licence OFL) et les composants libres restent soumis à leurs licences. L'application reprend les couleurs du drapeau de la Guinée, mais ce n'est pas un service de l'État ni de la Direction générale des douanes.
