# Journal des modifications

Format : [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/). Versions : [SemVer](https://semver.org/lang/fr/).

## [Non publié]

### Ajouté — Phase 1, backend (21 décembre 2026)
- API FastAPI v1 : authentification (Argon2id, JWT, rotation des jetons, limitation des tentatives), rôles et permissions du §14, documents, sommaire, articles, versions à une date, renvois, recherche française insensible aux accents, journal d'audit, OpenAPI.
- Base PostgreSQL : 19 tables, migrations Alembic 0001 et 0002, configuration de recherche `fr_unaccent`.
- Import traçable du Code et du Statut avec pages d'origine, statuts, empreintes et notes éditoriales.
- Paquet de données hors ligne SQLite FTS5 versionné (2026.12.0).
- Sauvegarde chiffrée et restauration ; Dockerfile, Docker Compose, Nginx HTTPS ; workflows GitHub Actions.
- 37 tests (couverture 96 %).
- `ARCHITECTURE.md`, `DATABASE_SCHEMA.md`, `SECURITY.md`, `TEST_PLAN.md`.

### Modifié
- Extraction du Code et transcription du Statut : pages PDF et imprimées pour chaque article.

### Ajouté — Phase 0 (20 décembre 2026)
- Structure du dépôt conforme au §16 du cahier des charges.
- Rapport d'audit (`docs/AUDIT_PHASE0.md`) et matrice de traçabilité (`docs/TRACEABILITY.md`).
- Fichiers de pilotage : `CLAUDE.md`, `ROADMAP.md`, `PROGRESS.md`, `DATA_SOURCES.md`.
- Script de contrôle d'intégrité des données juridiques et rapport généré (`data/exports/`).
- Empreintes SHA-256 des documents officiels.

### Sauvegardé
- Version 1.0.0 complète dans `legacy/v1-douanes-gn/`, sans modification.

## [1.0.0] — 20 décembre 2026 (V1 « Douanes GN »)

### Ajouté
- Consultation hors ligne du Code des douanes (467 articles) et du Statut particulier (63 articles).
- Sommaire, accès par numéro, recherche plein texte avec surlignage, renvois entre articles, favoris, notes, historique, mode sombre, taille du texte.
- Web installable (PWA), projets Android et iOS (Capacitor), application Windows (Electron).
