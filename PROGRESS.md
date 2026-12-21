# Suivi d'avancement

## Phase 0 — Audit (terminée le 20 décembre 2026)

### Objectifs

Examiner le répertoire et la version existante, inventorier les documents, contrôler les données, vérifier la faisabilité technique, sauvegarder l'existant, établir le plan de migration.

### Fichiers créés

- `CLAUDE.md`, `README.md`, `ROADMAP.md`, `PROGRESS.md`, `DATA_SOURCES.md`, `CHANGELOG.md`, `.gitignore`
- `CAHIER_DES_CHARGES.md` (copie du document fourni)
- `docs/AUDIT_PHASE0.md`, `docs/TRACEABILITY.md`
- `scripts/validation/controle_donnees_juridiques.py`
- `data/exports/rapport_integrite_phase0.md`, `data/exports/rapport_integrite_phase0.json`
- `documents/official/SHA256SUMS`
- Arborescence du §16 (dossiers vides pour les phases suivantes)

### Fichiers repris de la V1 (copies, sans modification)

- `legacy/v1-douanes-gn/` : projet V1 complet (sauvegarde)
- `documents/official/code-des-douanes-guinee-2015.pdf`, `documents/official/statut-particulier-personnel-douanes-2019.pdf`
- `data/extracted/code_douanes.json`, `data/extracted/statut_particulier.json`
- `data/raw/statut_ocr/page-01.txt` à `page-16.txt`
- `scripts/import/parse_code_douanes.py`, `scripts/import/statut_particulier_transcription.py`

### Fichiers modifiés

Aucun fichier de la V1 n'a été modifié.

### Fonctionnalités réalisées

Aucune fonctionnalité nouvelle : phase d'audit.

### Commandes exécutées

| Commande | Résultat |
|---|---|
| `sha256sum` sur les deux PDF | Empreintes enregistrées dans `documents/official/SHA256SUMS` |
| `git clone --depth 1 -b stable https://github.com/flutter/flutter.git` | Réussi |
| `flutter/bin/flutter --version` | **Échec** : téléchargement du SDK Dart refusé par le réseau (archive vide, « downloaded file is corrupt ») |
| `pip install fastapi uvicorn sqlalchemy alembic pydantic argon2-cffi pyjwt httpx pytest` (environnement virtuel) | Réussi : FastAPI 0.168.3, SQLAlchemy 2.1.10, Alembic 1.20.1 |
| `pip install postgresql-wheel` | Échec : paquet indisponible pour Python 3.13 (sans objet : PostgreSQL 16 est installé sur la machine) |
| `ls /usr/lib/postgresql/16/bin` ; `psql --version` | PostgreSQL 16.15 : `initdb`, `pg_ctl`, `postgres` présents |
| Création d'une table virtuelle FTS5 avec le module `sqlite3` de Python | Réussi : SQLite 3.53.1 avec FTS5 |
| `docker info` | Client 29.10.1 présent ; démon non confirmé |
| `python3 -I scripts/validation/controle_donnees_juridiques.py .` | Réussi : rapport d'intégrité généré |

Constats réseau antérieurs (même environnement, construction de la V1) : `dl.google.com`, `maven.google.com`, `services.gradle.org` et `repo1.maven.org` refusés ; `github.com` et ses téléchargements de versions accessibles.

### Tests réussis

- Concordance mot à mot Code extrait et PDF : 45 548 mots, 0 écart.
- Numérotation du Code : 467 articles, aucun manquant, aucun doublon, aucun vide.
- Structure du Code conforme à la table des matières (titres, chapitres, sections, sous-sections, paragraphes, subdivisions).
- Numérotation du Statut : 63 articles, aucun manquant, aucun doublon.

### Tests échoués

Aucun test de données. Échec de l'installation de Flutter (prérequis, voir ci-dessus).

### Anomalies

Voir `docs/AUDIT_PHASE0.md`, section 6 : pages d'origine non conservées, métadonnées réglementaires absentes, Statut non relu par une personne habilitée, contradiction entre les articles 2 et 8 du Statut, renvoi de l'article 41, arrêté de concordance absent, nom de la V1 pouvant suggérer un service officiel.

### Données manquantes

Douze documents sur quatorze (`DATA_SOURCES.md`, section 2), dont tout le contenu tarifaire et fiscal.

### Risques

Données fiscales absentes ; compilation mobile impossible dans l'environnement actuel ; confusion possible avec un service officiel ; ampleur du projet. Détail et mesures : `docs/AUDIT_PHASE0.md`, section 10.

### Décisions techniques

- La V1 est gelée dans `legacy/` et sert de référence de non-régression.
- Structure du dépôt conforme au §16 ; ajout du dossier `legacy/` pour la sauvegarde.
- Les données existantes restent en « Importé » (Code) et « À vérifier » (Statut) ; rien n'est déclaré « Validé ».

### Prochaines étapes

1. Recevoir les documents manquants.
2. Arrêter la technologie cliente et la voie de compilation.
3. Démarrer la phase 1 (fondations).

---

## Phase 1 — Fondations (en cours ; backend terminé le 21 décembre 2026)

### Décisions reçues

- Technologie cliente : **Flutter** (décision D-001).
- Compilation : **GitHub Actions** sur un dépôt du porteur du projet (décision D-002). Dépôt pas encore connecté.
- Documents manquants : le porteur du projet va les fournir (TEC, SH, circulaire 2024, lois de finances, CGI, textes d'application, SYDONIA, GUCEG, annuaire).

### Objectifs de la phase

Backend, base de données, migrations, authentification, rôles, API juridique, traçabilité des sources, paquet de données hors ligne, infrastructure, CI ; client Flutter dès que le dépôt GitHub est connecté.

### Fichiers créés

- `ARCHITECTURE.md` (décisions D-001 à D-012), `DATABASE_SCHEMA.md`, `SECURITY.md`, `TEST_PLAN.md`
- `backend/` : `app/` (core, models, schemas, security, services, api), `migrations/` (0001 schéma, 0002 rôles), `tests/` (6 fichiers), `pyproject.toml`, `requirements.txt`, `alembic.ini`, `.env.example`
- `data/extracted/documents.json` (manifeste des textes : métadonnées, empreintes, statuts, notes éditoriales)
- `data/exports/packs/douane-guinee-pro-juridique-2026.12.0.sqlite` et son manifeste
- `scripts/backup/sauvegarder.sh`, `scripts/backup/restaurer.sh`
- `infrastructure/docker/backend.Dockerfile`, `infrastructure/nginx/default.conf`, `docker-compose.yml`, `.env.example`
- `.github/workflows/backend.yml`, `.github/workflows/docker.yml`

### Fichiers modifiés

- `scripts/import/parse_code_douanes.py` : pages PDF et imprimées de chaque article.
- `scripts/import/statut_particulier_transcription.py` : page de chaque article (repérée dans l'OCR, débordements vérifiés sur les images).
- `data/extracted/code_douanes.json`, `data/extracted/statut_particulier.json` : régénérés avec les pages.
- `scripts/validation/controle_donnees_juridiques.py` : contrôle de la présence des pages.
- `.gitignore`, `docs/TRACEABILITY.md`, `ROADMAP.md`, `CHANGELOG.md`, `CLAUDE.md`.

### Fonctionnalités réalisées

- API v1 : inscription, connexion, rotation des jetons, déconnexion, profil ; documents ; sommaire ; articles filtrables et paginés ; article avec source, référence, pages, version, statut, note éditoriale, renvois entrants et sortants, articles voisins ; version applicable à une date ; recherche plein texte française insensible aux accents avec extraits surlignés et accès direct par numéro ; journal d'audit réservé aux administrateurs ; santé ; documentation OpenAPI (`/api/docs`).
- Import traçable des deux textes : 467 + 63 articles, 264 éléments de structure (255 pour le Code, 9 pour le Statut), 197 renvois résolus, empreintes vérifiées, ré-import sans effet.
- Paquet hors ligne SQLite (1,2 Mo) avec FTS5 et manifeste.
- Sauvegarde chiffrée et restauration vérifiée.

### Commandes exécutées

| Commande | Résultat |
|---|---|
| `python3 -I scripts/import/parse_code_douanes.py …` | 467 articles, structure inchangée, pages ajoutées |
| `python3 -I scripts/validation/controle_donnees_juridiques.py .` | 45 548 mots, 0 écart ; anomalie « pages » levée |
| `pip install psycopg[binary] pydantic-settings pydantic[email] coverage pytest-cov` | Réussi |
| Génération de la migration 0001 par `alembic revision --autogenerate` sur une base temporaire, puis ajout de la configuration `fr_unaccent` | Réussi |
| `python -m pytest --cov=app` (dans `backend/`) | **37 réussis, 0 échec, couverture 96 %** |
| `uvicorn app.main:create_app --factory` sur une base migrée et importée | `/api/v1/health` OK, `/api/docs` 200, recherche « contrebande » : 12 articles |
| `python -m app.cli build-pack …` sur une base neuve | Paquet 2026.12.0, SHA-256 `b95eb2b0…`, 530 articles |
| `docker ps` | Échec : démon Docker absent dans cet environnement |

### Tests réussis

37 tests : authentification et rôles (10), bibliothèque juridique et recherche (17), migrations et sécurité (7), paquet hors ligne et commandes (2), sauvegarde et restauration (1).

### Tests échoués

Aucun à la dernière exécution. Pendant le développement, deux attentes de test étaient erronées et ont été corrigées, sans retirer d'assertion :
- nombre de renvois : l'attente arbitraire « plus de 200 » a été remplacée par la valeur mesurée indépendamment (197 couples distincts, 0 non résolu) ;
- test des commandes : la sortie d'aide était lue comme du JSON ; le test vide désormais la sortie avant l'import.

### Anomalies

- Docker non exécutable ici : `Dockerfile`, Compose et Nginx sont écrits mais **non exécutés** ; ils le seront par la CI GitHub (`docker.yml`).
- Les workflows GitHub Actions sont écrits mais **pas encore exécutés** (dépôt non connecté).

### Données manquantes

Inchangé depuis la phase 0 (`DATA_SOURCES.md`, section 2) ; documents annoncés par le porteur du projet.

### Risques

- Développement Flutter sans SDK local : chaque vérification passe par la CI, ce qui ralentit les itérations.
- Le paquet hors ligne Web dépend de la présence de FTS5 dans la build WebAssembly de SQLite (à vérifier en CI).

### Décisions techniques

D-001 à D-012 dans `ARCHITECTURE.md`. Notamment : tables ajoutées au §9 (`role_permissions`, `refresh_tokens`, `login_attempts`, `legal_nodes`), textes consultables avec leur statut tant qu'aucun expert ne les a validés (D-005), dates d'effet inconnues laissées vides.

### Prochaines étapes

1. Connexion du dépôt GitHub, premier envoi, exécution des workflows backend et Docker.
2. Client Flutter : squelette, design system (charte du §7.1), base Drift alimentée par le paquet, écrans bibliothèque, article, recherche, favoris, notes ; workflow de compilation Android, iOS, Windows et Web.
3. Import des documents fournis (phase 3).
