# Journal des modifications

Format : [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/). Versions : [SemVer](https://semver.org/lang/fr/).

## [Non publié]

### Ajouté — Client 0.6.0 et paquet 2026.12.2 (21 décembre 2026)
- Paquet de données `douane-guinee-pro-donnees-2026.12.2` (schéma 3) : historique des versions des articles 59 et 75 affiché dans l'application.
- Trois APK Android : arm64-v8a (25,1 Mo), armeabi-v7a (22,9 Mo), universel (65,7 Mo) ; guide du choix dans le README du client.
- CI Android : cache des dépendances Gradle et nouvel essai en cas d'erreur de téléchargement (Maven Central « 429 »).

### Ajouté — Améliorations du client après revue (21 décembre 2026)
- Recherches récentes (base personnelle au schéma 2, migration depuis le schéma 1).
- Recherche limitée à un texte (« Rechercher dans ce texte » depuis le sommaire).
- Tableau de bord : textes récents de la bibliothèque.
- Paquet de données au schéma 3 : table `article_versions` (historique des versions des articles 59 et 75) ; le client lit les schémas 2 et 3.
- Tests : accessibilité (cibles tactiles, libellés, contraste) sur 13 écrans en clair et en sombre, parcours d'utilisation, temps de recherche, migration ; 111 tests, couverture 71,8 %.

### Corrigé — Client (21 décembre 2026)
- Boîte de note : contrôleur de texte libéré avant la fin de l'animation de fermeture.
- Cibles tactiles de 48 points : sommaire, lignes de chapitre du tarif, filtres de la recherche.
- Windows : programme renommé `DouaneGuineePro.exe`.

### Ajouté — Phase 2, client Flutter (21 décembre 2026)
- Application Flutter (`apps/mobile_desktop_web`, version 0.5.0) pour Android, iOS, Windows et Web, entièrement hors connexion à partir du paquet `douane-guinee-pro-donnees-2026.12.1`.
- Écrans : démarrage, présentation, tableau de bord, recherche globale, textes, sommaire, article, tarif (sections, chapitres, fiche marchandise), dictionnaire, documents et pages de la bibliothèque, favoris, notes, historique, réglages, à propos.
- Provenance affichée pour chaque article et chaque taux (source, version, statut, pages, empreinte) ; lien vers le document original.
- Favoris, notes et historique dans une base drift sur l'appareil ; export des notes.
- Thème clair et sombre, taille du texte, navigation adaptée au téléphone et à l'ordinateur, raccourcis clavier.
- Workflow `flutter.yml` : analyse, 65 tests (dont 13 captures d'écran), APK Android, Web, Windows, iOS non signé ; journal sur la branche `ci-journal`.
- Scripts : préparation du paquet et des polices, configuration des plates-formes et icônes, SQLite WebAssembly.

### Ajouté — Intégration continue (21 décembre 2026)
- Dépôt publié sur GitHub (`NALEN-sudo/Douane-pro`) ; workflows Backend et Docker exécutés avec succès sur le commit `99c367a`.
- Test Docker : contrôle du tarif, du dictionnaire et de la bibliothèque.

### Corrigé
- Image Docker : registre des sources et texte des pages ajoutés (nécessaires à l'import du tarif et de la bibliothèque).
- Workflows : `actions/checkout@v6`, `actions/setup-python@v6`, `actions/upload-artifact@v6` (Node.js 24).

### Ajouté — Phase 1 bis, sources officielles (21 décembre 2026)
- 41 documents officiels téléchargés (DGD, Journal officiel) avec registre, empreintes et script reproductible ; texte par page (OCR Tesseract pour environ 230 pages scannées, « À vérifier »).
- Tarif extérieur commun SH 2022 (version Guinée) : 21 sections, 97 chapitres avec notes, 1 226 positions, 6 379 lignes, 7 droits et taxes par ligne ; sigles des colonnes rattachés à leurs textes.
- Dictionnaire : 28 définitions de l'article 1er du Code des douanes.
- Bibliothèque documentaire : 41 fiches, 828 pages recherchables ; publications de l'OMD référencées sans reproduction.
- Versions « modifiées par la loi de finances 2017 » des articles 59 et 75 ; notes de vérification sur 19 autres articles.
- API : 6 routes `tarif`, `dictionnaire`, 3 routes `bibliotheque` ; paramètre `version` sur `GET /legal/articles/{id}` ; source de chaque version.
- Migration 0003 (7 tables, colonnes de texte et de droits).
- Paquet hors ligne v2 `douane-guinee-pro-donnees-2026.12.1` (textes, tarif, dictionnaire, bibliothèque).
- 57 tests (couverture 96 %).

### Modifié
- Paquet hors ligne renommé (`douane-guinee-pro-donnees-…`) : il ne contient plus seulement des textes juridiques.
- L'article 59 a pour version courante sa version LF 2017 (« À vérifier ») ; la version 2015 reste dans l'historique.
- Nombre de tables de la phase 1 corrigé : 18 (et non 19).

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
