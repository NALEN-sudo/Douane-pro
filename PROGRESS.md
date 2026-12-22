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

## Phase 2 — Client Flutter (21 décembre 2026)

### Demande

« Oui, continue » : réaliser le client Flutter annoncé (charte du §7.1, base locale alimentée par le paquet hors ligne, écrans de consultation, portage des fonctions de la V1 avec tests de non-régression, compilations Android, iOS, Windows et Web).

### Objectifs

Une application qui fonctionne entièrement hors connexion à partir du paquet `douane-guinee-pro-donnees-2026.12.1`, sans bouton inactif, sans donnée inventée, chaque article et chaque taux affichant sa source, sa page et son statut ; compilée et testée sur GitHub, pas seulement écrite.

### Fichiers créés

- `apps/mobile_desktop_web/` : `pubspec.yaml`, `analysis_options.yaml`, `.gitignore`, `README.md`.
- `lib/` : `main.dart`, `app.dart`, `routes.dart` ; `donnees/` (`paquet.dart`, `modeles.dart`, `utilisateur.dart`, `stockage.dart`, `ouverture*.dart`) ; `etat/fournisseurs.dart` ; `theme/` (`couleurs.dart`, `theme.dart`) ; `composants/` (coquille de navigation, badge de statut, texte juridique, surlignage, favori et note, filet national, états) ; `ecrans/` (13 fichiers) ; `outils/` (`texte.dart`, `sources.dart`, `application.dart`).
- `test/` : `outils_texte_test.dart`, `paquet_test.dart`, `utilisateur_test.dart`, `texte_juridique_test.dart`, `widget_test.dart`, `captures_test.dart`, `aide.dart`.
- `tool/` : `preparer_donnees.sh`, `preparer_polices.py`, `configurer_plateformes.py`, `telecharger_sqlite_wasm.sh`, `ci.sh`.
- `assets/polices/OFL-SourceSans.md`, `OFL-SourceSerif.md` (licences des polices).
- `.github/workflows/flutter.yml`.

### Écrans réalisés (§7.3)

Écrans 1, 2, 5 à 10, 20, 21 et 23 de la liste du §7.3 : démarrage, présentation, tableau de bord, recherche globale, bibliothèque juridique, consultation des articles, nomenclature tarifaire, fiche marchandise, favoris, historique, paramètres (11 sur 24). S'y ajoutent le sommaire d'un texte, le dictionnaire, la fiche et les pages d'un document de la bibliothèque, les notes et la page « À propos ». Les écrans liés au compte, au calcul, aux procédures, à l'assistant et à l'administration attendent les phases correspondantes ; ils ne sont pas affichés.

### Fonctionnalités réalisées

- Paquet hors connexion copié une fois par version dans le dossier de l'application et ouvert en lecture seule (Android, iOS, Windows) ; dans le navigateur, SQLite en WebAssembly avec le paquet en mémoire et la base personnelle dans IndexedDB.
- Recherche globale sur les textes, le tarif (code ou désignation), le dictionnaire et les pages de la bibliothèque : FTS5 insensible aux accents, extraits surlignés, article demandé directement (« art. 59 »), ligne tarifaire demandée par son code complet ; recherche simplifiée signalée si l'index plein texte échoue.
- Article : texte en caractères à empattement, puces et retraits du texte source, renvois cliquables (seulement ceux relevés à l'import), « Cet article renvoie à » et « Cité par », provenance (texte, version, statut expliqué, date d'application ou « non précisée dans la source », fichier et pages PDF, page imprimée, empreinte), lien vers le document original, note de vérification en évidence, historique des versions si le paquet le contient, note personnelle, article précédent et suivant (Alt+← et Alt+→), copie et partage avec la source et la mention « non officielle ».
- Tarif : sections et chapitres, notes de section et de chapitre, légende des 7 colonnes avec leurs sources, positions et lignes avec le droit de douane imprimé, fiche marchandise (taux décimaux affichés sans nombre à virgule flottante, exonérations, valeur imprimée quand elle diffère, notes, page du PDF, statut « À vérifier », aucun calcul).
- Favoris, notes (modification, suppression par note vide, copie et export de toutes les notes) et historique (une entrée par élément, 200 au plus, effaçable après confirmation), dans une base drift sur l'appareil.
- Réglages : thème système, clair ou sombre ; taille du texte de 85 % à 160 % ; version et empreinte des données ; présentation ; licences.
- Mise en page adaptée : barre de navigation en bas sur téléphone, rail latéral à partir de 840 points, rail étendu avec monogramme à partir de 1 240 points ; Ctrl+K ou Ctrl+F ouvre la recherche.
- Icônes de l'application, nom affiché et identifiant `com.douaneguineepro.app` (D-010) appliqués aux quatre plates-formes par `tool/configurer_plateformes.py`.

### Commandes exécutées

Sur GitHub Actions (Flutter 3.50.3), à chaque envoi : préparation du paquet et des polices, `flutter pub get`, `dart run build_runner build`, `flutter analyze --no-fatal-infos`, `flutter test --coverage`, puis dans des tâches séparées `flutter create --platforms=<plate-forme>`, `python tool/configurer_plateformes.py <plate-forme>`, `flutter build apk --release`, `flutter build web --release`, `flutter build windows --release`, `flutter build ios --release --no-codesign`. Le SDK Flutter ne peut pas être installé dans l'environnement de développement (réseau) : rien n'a été compilé localement. Les requêtes SQL du client ont été exécutées à part sur le vrai paquet (Python, SQLite avec FTS5) avant le premier envoi.

### Résultats réels de la CI

| Exécution | Commit | Analyse | Tests | Android | Web | Windows | iOS |
|---|---|---|---|---|---|---|---|
| n° 1 | `145c640` | 15 erreurs | compilation des tests impossible | échec | échec | échec | échec |
| n° 2 | `65aed6c` | aucun problème | 51 réussis, 1 échec | APK 65,5 Mo | réussi | réussi | réussi |
| n° 3 | `4a03d8e` | aucun problème | **65 réussis** | **réussi** | **réussi** | **réussi** | **réussi** |
| n° 4 | `409432f` | aucun problème | **65 réussis** | **réussi** | **réussi** | **réussi** | abandonnée par GitHub (pas de machine macOS attribuée) |

Exécution n° 3 : 5 min 57 s ; APK release de 65,5 Mo (SHA-256 `21d4c9ad…6a60` ; `ef5e426b…b0b4` à l'exécution n° 4) contenant le paquet de données (14,9 Mo), `libsqlite3.so` pour arm64-v8a, armeabi-v7a et x86_64 et les polices ; Web : `main.dart.js` (3,7 Mo), `sqlite3.wasm`, paquet en ressource ; Windows : `douane_guinee_pro.exe` avec `sqlite3.dll` ; iOS : `Runner.app` (36,3 Mo, non signé). Couverture des lignes par les tests : 64,7 % (2 358 sur 3 644), 64,8 % à l'exécution n° 4. L'exécution n° 4 ne change que du code Dart déjà compilé pour les trois autres plates-formes ; la compilation iOS sera refaite au prochain envoi. Les 65 tests comprennent 52 tests fonctionnels (outils de texte 12, paquet 18, base personnelle 7, texte juridique 5, interface 10) et 13 captures d'écran.

Les compilations sont dans les artefacts de chaque exécution (téléchargeables par le propriétaire du dépôt connecté à GitHub) ; le journal complet, `RESUME.md` et les captures sont sur la branche `ci-journal`.

### Tests de non-régression de la V1

Sommaire hiérarchique complet (Code et Statut), accès par numéro y compris « 356 bis », recherche insensible aux accents avec surlignage, renvois entre articles, favoris, notes, historique, mode sombre et taille du texte : chacun a son test, marqué « non-régression V1 ».

### Erreurs rencontrées et corrections

- Exécution n° 1 : la table drift des réglages s'appelait `Reglages`, comme la classe de lecture des réglages (conflit de noms, 13 erreurs) ; renommée `TableReglages` (table SQL `reglages` inchangée). `Match.start` est une propriété en Dart, pas une fonction : la position d'un renvoi est déduite de la fin de la correspondance.
- Exécution n° 2 : le test de recherche touchait la pastille « Dictionnaire », hors de l'écran sur un téléphone de 420 points ; le test fait d'abord défiler la liste. Aucune assertion n'a été retirée.
- Relecture des captures : les titres de section du tarif, imprimés en capitales sans accents (« REGNE VEGETAL »), devenaient « regne vegetal » ; ils restent désormais en capitales, faute de pouvoir rétablir les accents sans les inventer. Sur téléphone, le nom du texte, tronqué dans la barre de l'article, passe au-dessus du titre de l'article.
- Le connecteur GitHub de Claude ne peut ni créer ni modifier un workflow (`.github/workflows`, autorisation « workflows ») ni envoyer de fichier binaire : `flutter.yml` a été déposé dans les Téléchargements et envoyé par le porteur du projet ; les polices, icônes et dossiers de plate-forme sont produits par des scripts (D-017, D-018).

### Anomalies et limites connues

- ~~L'historique des versions d'un article ne s'affiche pas~~ : corrigé par le paquet 2026.12.2 (schéma 3), voir « Améliorations après revue ».
- Le lien « document original » mène au PDF publié (site officiel) quand la bibliothèque contient le même fichier, sinon à la copie du dépôt du projet : il demande une connexion.
- L'APK est signé avec la clé de débogage du modèle Flutter : installable pour essai, pas publiable. L'application iOS n'est pas signée (compte Apple Developer nécessaire).
- Non mesurés : temps de démarrage et de recherche sur appareil (T-13). Le contraste AA et la recherche sur la machine de la CI sont mesurés depuis (voir « Améliorations après revue »).

### Décisions techniques

D-016 à D-019 dans `ARCHITECTURE.md` : Material séparé du framework (`package:material_ui`), dossiers de plate-forme générés et configurés par script, polices produites depuis des sources figées, journal de CI publié sur la branche `ci-journal`.

### Prochaines étapes

1. ~~Paquet au schéma 3 et paquet 2026.12.2~~ (faits : l'historique des versions s'affiche dans le client).
2. Signature : clé de publication Android (AAB), compte Apple Developer, installateur Windows (MSIX).
3. Relecture experte des données « À vérifier » (taux du TEC, sigles AC et Us, textes lus par OCR).
4. Phase 3 : notes circulaires comme règles datées, moteur de calcul sur valeurs validées, écran du calculateur.

## Améliorations après revue (21 décembre 2026)

### Demande

« Je crois que c'est bon, mais il faut vérifier ce que tu peux améliorer encore. »

### Revue

Relecture des captures, du code et de la matrice de traçabilité. Points relevés : historique des recherches absent (M-25), « dernières mises à jour » absentes du tableau de bord (M-01), pas de recherche limitée à un texte (M-02), lignes du sommaire et du tarif sous 48 points de haut, contraste et performances non mesurés (T-05, T-13), couverture des tests à 64,8 %, programme Windows nommé `douane_guinee_pro.exe`, historique des versions des articles absent du paquet.

### Réalisé

- Recherches récentes : enregistrées à chaque recherche validée ou résultat ouvert (30 au plus, sans doublon), affichées quand le champ est vide, effaçables. Base personnelle au schéma 2, avec migration depuis le schéma 1 (favoris, notes et réglages conservés).
- Recherche limitée à un texte : bouton « Rechercher dans ce texte » sur le sommaire ; une pastille « Dans : … » rappelle la limite et permet de chercher partout.
- Tableau de bord : « Textes récents », les trois derniers documents datés de la bibliothèque (loi de finances 2026, notes circulaires de 2024).
- Cibles tactiles : articles du sommaire, lignes de chapitre du tarif et puces de filtre de la recherche portées à 48 points.
- Erreur corrigée : la boîte de saisie d'une note libérait son contrôleur de texte avant la fin de son animation de fermeture (« TextEditingController used after being disposed ») ; la boîte possède désormais son contrôleur.
- Windows : le programme s'appelle `DouaneGuineePro.exe`.
- Backend : paquet de données au schéma 3, avec la table `article_versions` (versions publiques des articles modifiés : articles 59 et 75, texte de 2015 « Importé » puis version LF 2017 « À vérifier »). Le client lit les deux schémas.
- Tests ajoutés : accessibilité (13 écrans × clair et sombre : cibles tactiles, libellés, contraste du texte), 13 parcours d'utilisation (un toucher qui manque sa cible fait échouer le test), recherche limitée, textes récents, recherches récentes, migration de la base personnelle, historique des versions, temps de recherche.

### Résultats réels

| Exécution | Commit | Analyse | Tests | Android | Web | Windows | iOS |
|---|---|---|---|---|---|---|---|
| Flutter n° 7 | `d29e856` | aucun problème | 103 réussis, 6 échecs | réussi | réussi | réussi | réussi |
| Flutter n° 8 | `afd4938` | aucun problème | **111 réussis** | **réussi** | **réussi** | **réussi** | **réussi** |
| Backend n° 3, Docker n° 3 | `3fd25ef` | — | réussis | — | — | — | — |

- Couverture des lignes : **71,8 %** (2 795 sur 3 894), contre 64,8 %.
- Recherche locale sur le paquet réel (machine de la CI) : 48 requêtes (12 recherches × 4 filtres), **8 ms au plus** ; objectif du §15 : moins de 500 ms.
- APK release de 65,7 Mo (SHA-256 `e4012c70…3b1d`) ; Windows : `DouaneGuineePro.exe`.
- Paquet au schéma 3 construit localement (2026.12.2, SHA-256 `cbfd8169…81b4`) : les 12 tables communes sont identiques ligne pour ligne à celles du paquet 2026.12.1 ; seules s'ajoutent les 4 versions des articles 59 et 75.

### Erreurs rencontrées et corrections

- Exécution n° 7 : les puces de filtre de la recherche ne faisaient que 36 points de haut (rangée trop basse) : rangée agrandie. La boîte de note : voir ci-dessus. Deux tests visaient une liste sans préciser laquelle (le champ de saisie a aussi sa zone de défilement) : la liste principale est désignée. Le test du dictionnaire et de la bibliothèque, qui montait l'application deux fois, est scindé en deux. Les vérifications du test « article suivant » ont été renforcées (elles étaient vraies avant même le toucher). Aucune assertion n'a été retirée.

### Paquet 2026.12.2 et APK par architecture (version 0.6.0)

- Paquet `douane-guinee-pro-donnees-2026.12.2` (schéma 3, SHA-256 `cbfd8169…81b4`) publié dans `data/exports/packs/` ; l'application affiche l'historique des versions des articles 59 et 75 (texte de 2015 « Importé », version LF 2017 « À vérifier »). Le paquet 2026.12.1 reste dans le dépôt.
- La CI produit trois APK : arm64-v8a (25,1 Mo), armeabi-v7a (22,9 Mo) et universel (65,7 Mo), chacun contrôlé (paquet de données et SQLite présents). Le guide du choix est dans `apps/mobile_desktop_web/README.md`.
- Compilation Android rendue robuste : dépendances Gradle gardées en cache d'une exécution à l'autre, nouvel essai après 2 puis 5 minutes en cas d'erreur de téléchargement seulement.
- Fichiers binaires et workflow envoyés par le porteur du projet depuis sa copie locale (commits `a5bb077` et `30627fd`) : le connecteur GitHub de Claude n'envoie ni binaire ni workflow.

| Commit | Analyse | Tests | Android | Web | Windows | iOS |
|---|---|---|---|---|---|---|
| `a5bb077` | aucun problème | 112 réussis | échec : Maven Central a répondu « 429 Too Many Requests » avant toute compilation | réussi | réussi | réussi |
| `f728687` | aucun problème | 112 réussis | même erreur 429 | réussi | réussi | réussi |
| `30627fd` | aucun problème | **112 réussis** | **réussi (3 APK)** | **réussi** | **réussi** | **réussi** |

Couverture des lignes : 72,7 % (2 832 sur 3 894). Le test de l'historique des versions s'exécute avec le paquet 2026.12.2 (il est ignoré avec un paquet au schéma 2).

### Reste à faire

- Lecteur d'écran (TalkBack, VoiceOver, Narrateur) et temps de démarrage à essayer sur appareil.
- Signature de publication (Android, iOS, Windows).

## Phase 3 — Notes circulaires datées et calculateur des droits et taxes (21 décembre 2026)

### Demande

« Tu peux continuer sur la phase 3 du cahier des charges : les notes circulaires datées et le calculateur des droits et taxes. »

Décisions du porteur du projet (questions posées avant de commencer) : calculer avec avertissement (chaque taxe montre sa source et son statut « À vérifier », le résultat est une estimation non validée, une taxe sans fondement d'assiette n'est pas calculée et le total est signalé incomplet) ; des bulletins de liquidation SYDONIA réels, noms masqués, seront fournis plus tard comme cas de référence validés ; assiette de la TVA : « je ne sais pas », donc le texte de l'arrêté d'application du TEC (art. 12) est suivi et marqué « À vérifier ».

### Sources exploitées

- Note circulaire N°000001/MB/DGD/SC du 3 janvier 2024 (applicable au 1er janvier 2024), relue sur les images des pages à 300 ppp. Annexe 1 : 43 lignes de 20 % à 35 %. Annexe 2 : 23 lignes de viandes de 35 % à 20 %. Annexe 3 (TAI, liste B) : 11 lignes. Annexe 4 (TCP, liste C) : 74 lignes. Contrôle contre le tarif : les annexes 1, 2 et 4 concordent exactement (codes existants, anciens taux identiques) ; dans l'annexe 3, deux lignes portent le code imprimé 2710.19.39.00 (rattachées à .10 et .90 avec une note) et 2710.12.50.00 n'existe pas dans le tarif (taux conservé, jamais appliqué).
- Note circulaire N°000016/MB/DGD/SC du 22 avril 2024 : redevance informatique de 50 000 à 100 000 GNF par déclaration, à partir du 1er mai 2024 (page 2). La date de début du montant de 50 000 GNF n'est pas connue.
- Arrêté A/2020/517 (version .doc convertie) : sigles de l'article 2, 81 régimes (annexe A), 125 codes additionnels (annexe B), 475 régimes fiscaux (annexe C : droit commun 48, liste explicite 325, franchise 61, particulier 40, inconnu 1).
- La note N°000005/2024 décrit la procédure d'exportation, sans taux : elle relève de la phase 4.

### Réalisé

- Données : `data/extracted/fiscalite/` (`nc_000001_2024.json`, `nc_000016_2024_ri.json`, `arrete_517_2020.json` produit par `scripts/import/parse_arrete_517.py`, `regles.json` : 16 règles).
- Backend : migration 0004 (7 tables, voir `DATABASE_SCHEMA.md`), commande `import-fiscal` (idempotente, journal d'import et d'audit), moteur `app/fiscal_engine/`, service et API (`/fiscalite/*`, `/tarif/codes/{code}/regles`, `/calculations`), paquet au schéma 4.
- Moteur (décisions D-020 et D-021) : règles choisies à la date de la déclaration, priorité (note circulaire avant tarif), règles expirées et contradictoires, arithmétique décimale exacte, arrondi au franc inférieur par article (art. 154), valeur en douane simplifiée avec avertissement, TVA sur la valeur en douane augmentée des droits liquidés (art. 12), droits de sortie sur le FOB et par tonne, franchises, régimes particuliers bloqués, accises jamais calculées faute d'assiette.
- Cas de calcul : 14 cas (`data/fixtures/calculs/cas_reference.json`), résultats attendus calculés indépendamment avec des fractions exactes (`scripts/validation/cas_calcul.py`). **Ils viennent des textes, pas de liquidations réelles** : ils contrôlent que le moteur applique les règles réunies, pas que ces règles sont celles de la douane. Ils couvrent les points du §17.1, sauf la taxe par quantité et les règles contradictoires, que les sources ne contiennent pas : ces deux points sont testés sur des règles de démonstration étiquetées.
- Paquet `douane-guinee-pro-donnees-2026.12.3` (schéma 4, SHA-256 `b1d5f2c7…2f9f`, 15 208 448 octets) : les 13 tables communes sont identiques à celles du paquet 2026.12.2 ; s'ajoutent les 6 tables du référentiel fiscal.
- Application 0.7.0 : écran Calculateur (date, devises et taux de change, articles avec régime et code additionnel ; résultat avec statut, totaux, détail de chaque droit, source et interprétation, réserves ; export CSV, copie ; simulation enregistrée, rouverte et recalculée), carte sur l'accueil, onglet « Simulations » dans Favoris (base personnelle au schéma 3), rubrique « Taux selon les textes datés » et bouton « Estimer les droits et taxes » sur la fiche marchandise.

### Résultats réels

| Exécution | Commit | Analyse | Tests | Android | Web | Windows | iOS |
|---|---|---|---|---|---|---|---|
| Backend n° 4, Docker n° 4 | `abfc4cb` | — | réussis (en local : 93 tests, couverture 96 %, moteur 93 %) | — | — | — | — |
| Flutter n° 13 | `abfc4cb` | 6 erreurs | non compilés | échec | échec | échec | échec |
| Flutter n° 14 | `2450cd6` | aucun problème | 145 réussis, 3 échecs | réussi | réussi | réussi | réussi |
| Flutter n° 15 | `da403f9` | aucun problème | **148 réussis** | **réussi (4 APK)** | **réussi** | **réussi** | abandonné par GitHub (aucun journal) |
| Flutter n° 16 | `4091101` (version 0.7.0) | aucun problème | **148 réussis** | **réussi (4 APK)** | **réussi** | **réussi** | **réussi** |

- Les 14 cas de calcul passent à l'identique côté serveur (PostgreSQL) et côté client (paquet hors connexion) : les deux moteurs donnent les mêmes montants, ligne par ligne.
- Exemple contrôlé à la main : pâtes alimentaires 1902.11.00.00, 12 500 USD FOB, fret 1 830,40, assurance 95,10, 1 USD = 8 650,25 GNF, déclaration du 16 mars 2026 : valeur en douane 124 784 181,375 GNF ; DD 35 % 43 674 463 ; RTL 2 495 683 ; accises exonérées ; PC 623 920 ; CA 311 960 ; TVA 30 940 237 (assiette 171 890 207,375) ; redevance informatique 100 000 ; total 78 146 263 GNF.
- Couverture des lignes du client : 72,8 % (3 988 sur 5 477). Backend : 96 % (moteur fiscal 93 %, référentiel 98 %).
- APK : arm64-v8a 25,9 Mo, armeabi-v7a 23,9 Mo, universel 68,4 Mo, x86_64 27,3 Mo ; iOS (sans signature) 37,7 Mo ; Windows `DouaneGuineePro.exe`.
- Captures de contrôle : `calculateur-resultat.png` et `fiche-1902-11.png` (branche `ci-journal`).

### Erreurs rencontrées et corrections

- Backend : le libellé du taux dépassait 32 caractères (sigles non fiscaux de l'arrêté exclus, taux écrit « 2 % ») ; champ Pydantic `date` en conflit avec le type (`import datetime as dt`) ; identifiant d'utilisateur des calculs en UUID ; l'analyse de l'annexe C prenait « TEC » pour un en-tête et coupait « 0,25% » sur la virgule décimale ; le droit commun cherchait des taxes absentes de la ligne ; avertissements d'interprétation émis pour des lignes exonérées. Tous corrigés avant l'envoi.
- Flutter n° 13 : la classe drift `Simulation` entrait en conflit avec la classe `Simulation` de Flutter (physique des animations) : renommée `SimulationEnregistree`. Paramètre `skip` des tests d'écran : booléen attendu.
- Flutter n° 14 : sur un écran étroit, la pastille « À vérifier » débordait de 13 à 48 points dans les lignes du résultat (le montant prenait la largeur) : le montant est passé sur la ligne du libellé. Aucune assertion n'a été retirée.
- Flutter n° 15 : la tâche iOS a été abandonnée par GitHub avant de démarrer (aucun journal) ; elle a réussi à l'exécution suivante (n° 16).
- Envoi : le fichier `arrete_517_2020.json` (232 Ko) et le paquet binaire dépassent ce que le connecteur GitHub peut envoyer ; l'ensemble de la phase 3 a été déposé dans la copie locale du porteur du projet, qui l'a envoyé (commit `abfc4cb`). Les corrections suivantes sont passées par le connecteur.

### Anomalies et limites connues

- **Aucune règle n'est validée** : tous les résultats sont des estimations non validées. Les cas de calcul viennent des textes ; ils seront remplacés ou complétés par des bulletins de liquidation SYDONIA réels.
- Accises : aucune assiette dans les sources réunies ; jamais calculées, résultat incomplet pour les lignes concernées (valeur imprimée sans unité, par exemple « 334 »).
- TAI et TCP : prévues pour 2024 seulement ; après 2024, « règle expirée » et résultat incomplet pour les lignes listées, tant qu'un texte plus récent n'est pas fourni.
- Assiette de la RTL, de la PC, de la CA, de la TE et du DUE : valeur en douane retenue par interprétation (l'arrêté A/2020/517 donne le taux sans l'assiette) ; DFU : poids net retenu (« par tonne » sans précision).
- Valeur en douane simplifiée (FOB + fret + assurance + autres frais) ; règles complètes des articles 30 à 37 à venir. Taux de change saisi à la main (pas de source BCRG en ligne).
- Exports PDF et Excel du calcul à faire (CSV et copie disponibles).
- 40 régimes fiscaux « particuliers » (conventions, paiement « adj ») ne sont pas calculés.

### Reste à faire

- Recevoir les bulletins de liquidation réels et en faire des cas de référence validés (§17.1) ; comparer ligne par ligne.
- Validation experte des 16 règles, puis passage au statut « Validé » (rôle de validation, phase 6).
- Exports PDF et Excel ; valeur en douane complète ; liste des taux de change.

## Auteur, droits et identité guinéenne — client 0.7.1 (21 et 22 décembre 2026)

### Demande

« Il faut ajouter le copyright : NALEN KEITA, +224 622 26 02 00, il faut ajouter le branding de Guinée. »

### Réalisé

- Mention « © 2026 NALEN KEITA. Tous droits réservés. », auteur et contact (+224 622 26 02 00, appel en un toucher par un lien `tel:`) : pied de page du tableau de bord, écran de démarrage, réglages, « À propos » (rubrique « Auteur et droits »), page des licences ; signature « Douane Guinée Pro — © 2026 NALEN KEITA » des textes copiés, partagés ou exportés (article, fiche marchandise, notes, calcul en CSV et en texte) ; propriétés du programme Windows (`CompanyName`, `LegalCopyright`) ; métadonnées de la version Web (`author`, `copyright`) ; description et contact de l'API ; README.
- Drapeau de la Guinée (`DrapeauGuinee`, trois bandes verticales, proportions 3:2) dans l'en-tête du tableau de bord, sur l'écran de démarrage, dans « À propos » et la page des licences ; bande tricolore de l'icône agrandie (9 % de la hauteur au lieu de 5,5 %).
- Choix : ni armoiries de la République ni logo de la Direction générale des douanes, l'application ne devant pas se présenter comme un service officiel sans autorisation (§22). Ils pourront être ajoutés sur autorisation.

### Défauts trouvés et corrigés

- Le filet aux couleurs nationales (`FiletNational`), prévu depuis la phase 2 sous les en-têtes, n'avait jamais été visible : ses bandes, des `ColoredBox` sans enfant, n'avaient aucune hauteur. Elles sont maintenant étirées ; un test vérifie leurs dimensions et la capture du tableau de bord montre le filet.
- Page « À propos » : la légende des statuts, en colonne de largeur fixe (120 points), débordait avec un grand texte. Révélé par le nouveau test (Flutter n° 19, `6345358`) ; la pastille passe au-dessus de son explication. La page est désormais contrôlée par les tests d'accessibilité.
- Compilation Android de l'exécution n° 20 (`19f79f2`) arrêtée par un NDK téléchargé tronqué (« Error reading Zip content »), sans rapport avec le code : la CI relance désormais la compilation dans ce cas aussi (commit `0bfca98`, envoyé par le porteur du projet, le fichier de la CI étant protégé contre l'écriture à distance).

### Résultats réels

| Exécution | Commit | Analyse | Tests | Android | Web | Windows | iOS |
|---|---|---|---|---|---|---|---|
| Backend n° 5 | `6345358` | — | réussis (en local : 93 tests) | — | — | — | — |
| Flutter n° 17 et 18 | `9058b04`, `7b62f64` | annulées par l'envoi suivant | | | | | |
| Flutter n° 19 | `6345358` | aucun problème | 152 réussis, 1 échec (débordement « À propos ») | réussi | réussi | réussi | réussi |
| Flutter n° 20 | `19f79f2` | aucun problème | 155 réussis | échec (NDK tronqué) | réussi | réussi | réussi |
| Flutter n° 21 | `55c6f13` | aucun problème | réussis | réussi | réussi | réussi | réussi |
| Flutter n° 22 | `0bfca98` | aucun problème | **156 réussis** | **réussi (4 APK)** | **réussi** | **réussi** | **réussi** |

- Couverture des lignes du client : 74,7 % (4 128 sur 5 527).
- APK de l'exécution n° 22 : arm64-v8a 25,9 Mo, armeabi-v7a 23,9 Mo, universel 68,4 Mo, x86_64 27,3 Mo ; iOS 37,7 Mo ; Windows `DouaneGuineePro.exe`.
- Capture du tableau de bord : drapeau dans l'en-tête, filet tricolore de 5 points sous l'en-tête (contrôlé sur l'image).


## Signature Android permanente : mises à jour sans désinstaller (22 décembre 2026)

### Demande

« C'est possible que la mise à jour se fasse sur la version que j'ai déjà installée sur mon téléphone ? » Réponse : pas de façon sûre jusque-là. Android n'accepte une mise à jour que si elle est signée par la même clé, et les APK étaient signés par la clé de test de la machine de construction de GitHub, qui n'est pas garantie d'une exécution à l'autre. Le porteur du projet a accepté la mise en place d'une clé permanente.

### Réalisé

- Clé RSA 4096 bits (PKCS12, alias `douaneguineepro`, certificat « NALEN KEITA, Douane Guinee Pro, Conakry, GN », valable jusqu'au 9 mai 2054) créée sur le poste du porteur du projet (dossier `Douane-Guinee-Pro-signature` de ses Téléchargements), mot de passe aléatoire de 48 caractères jamais affiché dans la conversation ni écrit dans le dépôt. Empreinte SHA-256 du certificat : `2C:81:EE:A4:9B:CE:B5:F3:23:45:7E:6E:FA:44:14:59:85:15:9A:43:F4:A7:7A:C5:49:82:8B:1B:2A:1B:0F:6E`.
- Secrets du dépôt enregistrés par le porteur du projet : `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`.
- CI : la clé est écrite dans le dossier temporaire du job ; `tool/configurer_plateformes.py` ajoute la configuration de signature `release` au projet Android quand `ANDROID_KEYSTORE_PATH` est fourni (clé de test sinon) ; le mot de passe n'est transmis qu'aux étapes de compilation et de contrôle ; l'étape « Contrôler les APK » affiche l'empreinte du certificat de chaque APK et échoue si elle diffère de celle de la clé.

### Résultats réels (Flutter n° 23, `e758e09`)

- Analyse et tests : réussis. Web et Windows : réussis.
- Android : « Signature : clé permanente » ; les 4 APK (arm64-v8a, armeabi-v7a, universel, x86_64) portent le certificat `2c81eea4…1b0f6e`, identique à l'empreinte attendue. Aucun mot de passe ni contenu de la clé dans le journal.
- iOS : tâche abandonnée par GitHub avant de démarrer (aucun journal), comme à l'exécution n° 15 ; le code iOS est le même qu'à l'exécution n° 22, réussie.

### Passage à la clé permanente sur un téléphone

Une dernière désinstallation est nécessaire, l'application installée étant signée par l'ancienne clé de test : exporter les notes (Favoris, onglet Notes), désinstaller, installer l'APK de l'exécution n° 23 ou d'une exécution suivante. Ensuite, chaque version s'installe par-dessus la précédente en gardant les données.

## Inscription facultative et décompte des utilisateurs — client 0.8.0 (22 décembre 2026)

### Demande

« Première utilisation : que l'application présente un champ de saisie pour l'e-mail et un bouton Valider, pour que je puisse connaître le nombre d'utilisateurs de l'application. » Choix du porteur du projet : réception par Google Forms ; e-mail facultatif avec « Plus tard ».

### Réalisé

- Écran « Bienvenue sur Douane Guinée Pro » (`lib/ecrans/inscription.dart`), proposé une fois après la présentation : champ e-mail (adresse contrôlée), « Valider », « Plus tard », texte d'information (destinataire, usage, absence de partage, signalement anonyme de l'installation, contact pour la suppression).
- `lib/donnees/inscription.dart` : identifiant d'installation tiré au hasard (32 chiffres hexadécimaux), choix mémorisé dans la base personnelle, envoi au formulaire Google (adresse, identifiant, version, système) sans faire attendre l'utilisateur ; hors connexion, nouvel essai à chaque lancement jusqu'à réussite ; un seul envoi par choix.
- « Plus tard » compte l'installation sans adresse. Réglages : « Mon inscription » (état, inscription ou changement d'adresse ; « Annuler » ne change rien).
- Formulaire « Douane Guinée Pro – inscriptions » créé par le porteur du projet (sans collecte d'adresse par Google, sans connexion obligatoire) ; champs relevés sur la page publique du formulaire ; une réponse d'essai (`essai@exemple.gn`, installation `essai-verification-claude`) envoyée le 22 décembre 2026, acceptée par Google (code 200), à supprimer dans l'onglet Réponses.
- Android : permission Internet ajoutée par `tool/configurer_plateformes.py`.
- Tests : `inscription_test.dart` (adresses, service, envoi unique, reprise hors connexion, écran, présentation, réglages, formulaire configuré), écran ajouté aux tests d'accessibilité et aux captures.

### Résultats réels

- Flutter n° 26 (`b90162f`, formulaire pas encore relié) : 169 tests réussis, couverture 75,2 % ; Android signé par la clé permanente ; Web et Windows réussis ; iOS abandonné par GitHub (aucun Mac disponible).
- Exécution 51023200423 (`e59f21b`, formulaire relié) : **170 tests réussis**, couverture 75,2 % ; **Android (4 APK, certificat `2c81eea4…1b0f6e`), Web, Windows et iOS réussis**.

### Limites

- L'adresse du formulaire est publique (dépôt) : des réponses fantaisistes peuvent y être envoyées. L'identifiant d'installation permet d'écarter les doublons ; le nombre de réponses est un ordre de grandeur, pas une statistique certifiée.
- Version Web : la réponse de Google ne peut pas être lue par le navigateur ; l'envoi est tenté une fois et considéré comme fait.
- Données personnelles : l'adresse e-mail est une donnée personnelle ; le texte d'information de l'écran indique son usage et le moyen d'en demander la suppression. Une mention plus complète (durée de conservation, droits d'accès) pourra être ajoutée.

## Mise à jour depuis l'application — client 0.9.0 (22 décembre 2026)

### Demande

« La version que je viens d'installer devrait faire la mise à jour directement. »

### Réalisé

- `lib/donnees/mise_a_jour.dart` : lecture de `https://github.com/NALEN-sudo/Douane-pro/releases/latest/download/version.json` (délai de 20 s), comparaison avec la version installée, choix de l'APK selon l'architecture du téléphone (déduite de `Platform.version`, sinon APK universel), téléchargement en flux avec progression, contrôle de la taille et de l'empreinte SHA-256 annoncées (fichier supprimé en cas d'écart). Parties dépendantes de la plate-forme dans `mise_a_jour_io.dart` et `mise_a_jour_web.dart` (rien dans le navigateur : la version Web est toujours la dernière).
- `lib/composants/mise_a_jour.dart` : bandeau « Nouvelle version X disponible » sur le tableau de bord (vérification au lancement, silencieuse en cas d'échec), feuille « Télécharger et installer (N Mo) » avec barre de progression puis installateur d'Android (`open_filex`) ; ailleurs ou en cas d'échec, « Ouvrir la page de téléchargement ». Réglages : « Rechercher une mise à jour » (version installée, message si aucune version plus récente ou si la vérification échoue).
- Android : permission `REQUEST_INSTALL_PACKAGES` ajoutée par `tool/configurer_plateformes.py` (avec `INTERNET`).
- CI (`.github/workflows/flutter.yml`, envoyé par le porteur du projet, commit `9b961ff`) : tâche « Publication de la version Android », après « Analyse et tests » et « Android », sur poussée vers `main` seulement ; elle ne fait rien si la clé permanente n'est pas disponible ou si l'étiquette `v<version>` existe déjà ; sinon elle écrit `version.json` (version, build, date, notes, et pour chaque APK fichier, taille et SHA-256) et crée la publication avec `gh release create`.
- Tests : `mise_a_jour_test.dart` (comparaison de versions, architecture, description et adresses, recherche : version plus récente, même version, 404, 500, description illisible, hors connexion ; téléchargement : réussite avec progression, fichier altéré refusé et supprimé, 404 ; bandeau et feuille ; ligne des réglages).

### Résultats réels

- Flutter n° 29 (`9b961ff`) : 179 tests réussis, 2 en échec (`mise_a_jour_test.dart`, recherche) : la réponse simulée par `http.Response(String, …)` était encodée en Latin-1 et le service décode en UTF-8, comme il le faut pour le fichier de GitHub. Compilations Android, Web, Windows et iOS réussies ; publication non faite (tests en échec).
- Flutter n° 30 (`ab0c20f`, réponses simulées en UTF-8, contrôle des accents des notes) : **181 tests réussis**, couverture 74,9 % ; Android, Web et Windows réussis ; iOS annulé par GitHub (aucun Mac disponible), le code de l'application étant celui de l'exécution n° 29 où iOS a réussi ; **publication [v0.9.0](https://github.com/NALEN-sudo/Douane-pro/releases/tag/v0.9.0) créée** : `douane-guinee-pro-arm64-v8a.apk` (26 631 357 octets), `douane-guinee-pro-armeabi-v7a.apk` (24 655 617 octets), `douane-guinee-pro-universel.apk` (70 021 017 octets), `version.json`.
- Contrôle après publication : `version.json` téléchargé par l'adresse utilisée par l'application ; tailles et empreintes SHA-256 des 3 APK conformes ; certificat de signature v2 des 3 APK : `2c81eea4…1b0f6e` (clé permanente) ; permissions `INTERNET` et `REQUEST_INSTALL_PACKAGES` et fournisseur de fichiers présents dans le manifeste.

### Mise en service sur un téléphone

La version 0.8.0 ne contient pas la vérification : installer une fois la 0.9.0 depuis la publication, par-dessus la 0.8.0 (même clé, aucune désinstallation). Les versions suivantes sont proposées dans l'application.

### Publier une nouvelle version

Augmenter `version` dans `pubspec.yaml` (et le numéro de build) et `versionApplication` dans `lib/outils/application.dart`, réécrire `nouveautes.txt`, pousser sur `main` : la CI publie la version si les tests et la compilation Android réussissent.

### Limites

- Android demande toujours de confirmer l'installation, et une fois d'autoriser l'application à installer des applications : sans Play Store, aucune installation silencieuse n'est possible.
- Les APK et `version.json` sont publics (publication GitHub du dépôt public).
- Sécurité : la description et les APK viennent de la même publication, en HTTPS ; l'empreinte contrôle l'intégrité du téléchargement ; Android refuse d'installer par-dessus l'application un APK signé par une autre clé.
- iOS et Windows : la vérification affiche le bandeau, mais l'installation se fait par la page de téléchargement (aucun programme Windows ni iOS n'est encore publié).

## Préparation de Google Play — en pause (22 décembre 2026)

### Demande puis décision

« Nous allons la publier maintenant sur Google Play », puis : « pour le moment on n'a qu'à arrêter le déploiement sur Play Store ». Choix du porteur du projet avant la pause : compte personnel à créer, même clé de signature que la version GitHub, version GitHub conservée.

### Sur `main`

- Canal de distribution (`canalCompilation`, `canalDistributionProvider`, `versionGooglePlayProvider`) : en `play`, aucune recherche ni installation de mise à jour, ligne « Mises à jour » vers Google Play ; défaut `github`, sans changement de comportement.
- `POLITIQUE_CONFIDENTIALITE.md` et lien « Politique de confidentialité » (réglages, écran d'inscription). Version toujours 0.9.0 : ces changements seront livrés avec la prochaine version publiée.
- CI Flutter n° 32 (`64e6907`) : échec de compilation (import manquant dans `fournisseurs.dart`) ; n° 33 (`ee67958`) : **186 tests réussis**, couverture 74,9 %, Android, Web, Windows et iOS réussis ; publication non refaite (version inchangée).

### Prêt mais non envoyé

- Tâche CI « Google Play (AAB) » : paquet `.aab` signé par la clé permanente, contrôles par bundletool (nom de paquet, autorisations refusées par Google Play absentes, version d'Android ciblée 36 au moins), paquet joint à la publication GitHub. Option `CANAL_DISTRIBUTION=play` de `tool/configurer_plateformes.py` (retrait des autorisations d'installation de paquets, de lecture des photos, vidéos, sons et du stockage partagé). Fichiers chez le porteur du projet : `Téléchargements\flutter-google-play.yml` et `Téléchargements\configurer_plateformes-play.py` (le workflow ne peut pas être écrit par le connecteur).
- Fiche Google Play : textes (titre, description courte de 78 caractères, description complète de 2 154 caractères avec la mention « non officielle » et les sources dgd.gov.gn et journal-officiel.sgg.gov.gn), icône 512 × 512, image de présentation 1024 × 500, 6 captures légendées 1080 × 1920, dans `Téléchargements\Douane-Guinee-Pro-Google-Play`.
- Guide pas à pas (document Claude « Publier Douane Guinée Pro sur Google Play ») : compte, clé (PEPK), fiche, questionnaires, test fermé de 12 testeurs pendant 14 jours, production.

### Constats à garder pour la reprise

- L'APK GitHub déclare, par le module `open_filex`, des autorisations de lecture des photos, vidéos et sons (jamais demandées à l'utilisateur) ; Google Play les refuserait, d'où leur retrait dans la version Play.
- Version d'Android ciblée 36 et nom de paquet `com.douaneguineepro.app` : conformes.

