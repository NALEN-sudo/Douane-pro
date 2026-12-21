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

## Phase 1 bis — Intégration des sources officielles (21 décembre 2026)

### Demande

« Il faut chercher ces fichiers sur le net et tu les intègres. » Le porteur du projet a autorisé le téléchargement depuis dgd.gov.gn et journal-officiel.sgg.gov.gn.

### Objectifs

Télécharger les documents manquants depuis les sources officielles, les tracer (empreintes, registre), en extraire les données sans rien inventer, les intégrer au backend et au paquet hors ligne avec leur statut.

### Fichiers créés

- `documents/sources/sources_officielles.json`, `documents/sources/registre.json`, `documents/official/<catégorie>/…` (37 fichiers versionnés), `documents/official/SHA256SUMS`.
- `scripts/import/telecharger_sources.py`, `scripts/import/extraire_texte_sources.py`, `scripts/import/parse_tec.py`, `scripts/import/preparer_bibliotheque.py`, `scripts/validation/comparer_code_consolide.py`.
- `data/raw/texte/<id>/` (texte par page et `meta.json`), `data/raw/inventaire_sources.json`.
- `data/extracted/tec_sh2022.json`, `bibliotheque.json`, `glossaire_code_douanes.json`, `code_douanes_consolide_2017.json`.
- `data/exports/rapport_tec_sh2022.md`, `data/exports/rapport_comparaison_code_2017.md`, `data/exports/packs/douane-guinee-pro-donnees-2026.12.1.sqlite` et son manifeste.
- `backend/app/models/tariff.py`, `backend/app/schemas/reference.py`, `backend/app/services/reference_import.py`, `backend/app/services/reference_service.py`, `backend/migrations/versions/0003_tarif_bibliotheque_glossaire.py`, `backend/tests/test_reference.py`.

### Fichiers modifiés

`backend/app/models/legal.py` (texte des pages, droits, catégorie, source des versions), `legal_service.py` (version précise, source de la version, textes seuls dans la liste des documents), `routes.py` (10 routes), `cli.py` (`import-references`, `import-all`), `datapack_service.py` (paquet v2), `tests/conftest.py`, `tests/test_legal.py`, `tests/test_datapack_cli.py`, `.gitignore`, `DATA_SOURCES.md`, `ARCHITECTURE.md` (D-013 à D-015), `DATABASE_SCHEMA.md`, `ROADMAP.md`, `docs/TRACEABILITY.md`, `CHANGELOG.md`, `CLAUDE.md`.

### Fonctionnalités réalisées

- Tarif : consultation par chapitre (notes de section et de chapitre), fiche de ligne (libellé, intitulés parents, unité, catégorie, 7 droits et taxes avec valeur imprimée, taux décimal, exonération, note, page source), recherche par code (préfixe, points facultatifs) et par désignation (insensible aux accents).
- Dictionnaire : 28 définitions de l'article 1er du Code, avec leur référence (« article 1, 26° »).
- Bibliothèque : 41 fiches (nature, référence, date si connue, droits, lien, empreinte, statut, part d'OCR) ; lecture page par page ; recherche plein texte avec extraits surlignés ; publications de l'OMD en lien seulement (403 sur leurs pages).
- Code : versions LF 2017 des articles 59 et 75 (« À vérifier », fichier source et page propres, date d'effet inconnue laissée vide) ; notes de vérification sur 18 articles divergents et sur l'article 330 absent de la consolidation ; lecture de toute version de l'historique.

### Commandes exécutées

| Commande | Résultat |
|---|---|
| `scripts/import/telecharger_sources.py` | 41/41 téléchargés ; tailles identiques à celles annoncées par les serveurs |
| `scripts/import/extraire_texte_sources.py --jobs 2` | Texte de toutes les pages ; environ 230 pages en OCR |
| `scripts/import/parse_tec.py` | 6 379 lignes, 0 sans libellé, 0 position sans intitulé, 10 anomalies documentées |
| `scripts/validation/comparer_code_consolide.py` | 2 articles marqués LF 2017, 18 divergents, 1 absent |
| Migration 0003 générée par `alembic revision --autogenerate` sur base temporaire, contraintes de contrôle ajoutées à la main | Réussi |
| `python -m pytest --cov=app` | **57 réussis, 0 échec, couverture 96 %** |
| `python -m app.cli migrate`, `import-all`, `build-pack data/exports/packs 2026.12.1` sur base neuve | Réussi ; paquet de 14,9 Mo, SHA-256 `0a81ee7d…` |
| `uvicorn app.main:create_app --factory` puis appels HTTP réels | `health` 200 ; `tarif/codes/8703.23.11.00` 200 ; code inexistant 404 ; recherche « riz décortiqué » trouve 1006.20.00.00 ; dictionnaire « zone frontalière » 2 termes ; bibliothèque « admission temporaire » trouve l'arrêté 517 |

### Tests réussis

57 tests : authentification et rôles (10), bibliothèque juridique (17), migrations et sécurité (7), paquet hors ligne et commandes (2), sauvegarde (1), tarif, dictionnaire, bibliothèque et versions (20).

### Tests modifiés (aucune assertion retirée)

- `test_text_in_database_matches_extracted_data` : la requête est limitée aux versions tirées du PDF de 2015, ce que le test contrôle ; une assertion est ajoutée sur les deux versions LF 2017.
- `test_article_traceability` : la version 2015 de l'article 59 n'est plus la version courante ; le test la demande dans l'historique (`?version=`) et garde toutes ses assertions.
- `test_build_pack` : l'article 59 du paquet porte désormais sa version LF 2017 ; l'attente est mise à jour, une assertion vérifie qu'un article non modifié (article 1er) garde ses pages d'origine, et des assertions couvrent le tarif, le dictionnaire et la bibliothèque.
- `test_cli` : nom de paquet `douane-guinee-pro-donnees-…` ; ajout de `import-references`.

### Erreurs rencontrées et corrections

- Extraction du TEC : valeurs d'une même rangée réparties sur deux hauteurs, mots de libellé débordant dans les colonnes de droits, code placé en haut, au milieu ou en bas de sa cellule, rangées coupées entre deux pages, numéro de position centré dans son intitulé. Corrigé par une lecture par cellules (seuils mesurés : interligne 7,8 à 8 points, rangées espacées d'au moins 9,3 points, libellé terminé avant x = 314). 258 intitulés de position étaient vides ou coupés lors d'un premier essai réel de l'API ; ramenés à 0.
- Le premier commit des sources contenait les publications de l'OMD ; il a été amendé avant tout envoi pour les retirer.

### Anomalies

- TEC : 23 lignes où la catégorie et le DD ne concordent pas avec l'arrêté d'application (art. 8), signalées sur la valeur DD ; « Essence d'auto ordinaire » a des valeurs mais pas de code dans le document ; 4 libellés ont un mot introuvable tel quel sur la page, car il y est collé à un tiret (« -Concombres ») : le libellé extrait est correct.
- Sigles : AC (Accises) déduit de l'ordre de l'article 9 ; « Us » et le renvoi « ** » non définis.
- La consolidation « LF 2017 » est l'œuvre de droit-afrique.com, hébergée sur le site du Journal officiel : ce n'est pas la loi de finances elle-même.
- Textes OCR (confiance moyenne de 58 à 93 % selon les documents) non relus.
- Docker et GitHub Actions non exécutables dans cet environnement ; exécutés depuis sur GitHub (voir la section suivante).

### Données manquantes

CGI en vigueur, LFR 2026, loi de finances 2017, arrêté de concordance des grades, guides SYDONIA complets, coordonnées des bureaux (voir `DATA_SOURCES.md`).

### Risques

- Les taux du TEC sont « À vérifier » : aucun calcul de droits ne doit s'appuyer dessus avant validation experte.
- Le dépôt pèse désormais environ 120 Mo (PDF officiels) ; à surveiller si d'autres sources s'ajoutent (Git LFS envisageable).

### Décisions techniques

D-013 (bibliothèque et droits), D-014 (tarif : valeur imprimée, taux seulement si la source l'exprime), D-015 (versions issues d'une consolidation) dans `ARCHITECTURE.md`.

### Prochaines étapes

1. ~~Relier le compte GitHub, premier envoi et exécution des workflows~~ : fait (section suivante).
2. Client Flutter : écrans tarif, dictionnaire et bibliothèque en plus de ceux de la phase 2.
3. Relecture experte : taux du TEC, sigles AC et Us, textes OCR prioritaires (circulaire 000001/2024, arrêté 517, barème transactionnel).
4. Phase 3 : notes circulaires comme règles datées, moteur de calcul sur valeurs validées.

## Intégration continue sur GitHub (21 décembre 2026)

### Envoi du dépôt

Le lien entre le compte GitHub et l'environnement de développement n'étant pas actif, le dépôt a été transmis sous forme de bundle git (113 Mo, empreinte `97e34a48…80cd`), déposé dans les Téléchargements du porteur du projet, puis envoyé par lui-même avec `git push -u origin main` depuis PowerShell (Git for Windows 2.56.1). Vérification : 9 commits sur `NALEN-sudo/Douane-pro`, dernier commit `99c367a`, identique au dépôt local. Le dépôt est **public**.

### Résultats réels

| Workflow | Exécution | Commit | Durée | Résultat | Étapes |
|---|---|---|---|---|---|
| Backend | n° 1, lancée à la main | `99c367a` | 55 s (job) | **Réussi** | Dépendances, « Tests et couverture » (`--cov-fail-under=90`), artefact `couverture-backend` |
| Docker | n° 1, lancée à la main | `99c367a` | 33 s (job) | **Réussi** | Construction de l'image, base et API démarrées (migrations 0001 à 0003), API en bonne santé, import des textes, 530 articles servis |
| Backend | n° 2, déclenchée par l'envoi | `4a56bd9` | 1 min 16 s (exécution) | **Réussi** | Mêmes étapes, briques en Node.js 24 ; plus d'avertissement Node.js 20 |
| Docker | n° 2, déclenchée par l'envoi | `4a56bd9` | 49 s (job) | **Réussi** | Mêmes étapes, plus « Importer tarif, dictionnaire et bibliothèque, puis interroger l'API » (ligne 0101.21.00.00, 97 chapitres, 28 termes, 41 documents dont 4 sans texte) |

Les journaux détaillés ne sont lisibles qu'avec une session GitHub du propriétaire : le nombre de tests exécutés n'a pas été relevé sur GitHub ; il est de 57 en local.

La mise à jour `4a56bd9` a été transmise par un bundle incrémental (4 Ko) et envoyée par le porteur du projet ; les deux workflows se sont alors déclenchés seuls. Le connecteur GitHub de Claude a ensuite été installé sur le dépôt pour permettre l'enregistrement direct des modifications.

Les workflows ne se sont pas lancés seuls au premier envoi : leurs filtres de chemins n'ont, semble-t-il, pas de version de référence dans un dépôt vide. Ils ont été lancés à la main (« Exécuter le flux de travail »).

### Corrections apportées ensuite

- Briques GitHub mises à jour vers leurs versions Node.js 24 : `actions/checkout@v6`, `actions/setup-python@v6`, `actions/upload-artifact@v6` (avertissement de GitHub sur Node.js 20).
- Image Docker : ajout du registre des sources (`documents/sources`) et du texte des pages (`data/raw/texte`), nécessaires à `import-references` ; sans eux, l'import du tarif et de la bibliothèque échouait dans l'image.
- Test Docker étendu : import du tarif, du dictionnaire et de la bibliothèque, puis contrôle de la ligne 0101.21.00.00 (DD 5, TVA exonérée), des 97 chapitres, des 28 termes et des 41 documents dont 4 sans texte.
- Filtres de déclenchement élargis aux données (`data/raw/texte`, `documents`).
- Vérification préalable : les commandes du nouveau test, extraites du fichier du workflow, ont été exécutées sur un serveur local alimenté par une arborescence identique à celle de l'image (fichiers suivis par git seulement, donc sans les publications de l'OMD) : toutes réussies.
