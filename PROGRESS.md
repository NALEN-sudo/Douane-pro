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
