# Feuille de route

Chaque phase se termine par un rapport dans `PROGRESS.md`, une mise à jour de `docs/TRACEABILITY.md` et une entrée dans `CHANGELOG.md`. Une phase n'est déclarée terminée que si ses tests passent et si ses compilations ont réellement été exécutées.

## Vue d'ensemble

| Phase | Contenu | Prérequis | État |
|---|---|---|---|
| 0 | Audit | — | **Terminée** |
| 1 | Fondations : dépôt, backend, base, design system, client, CI | — | **Terminée** : backend, client Flutter et CI sur GitHub (4 plates-formes compilées) ; sources officielles intégrées (1 bis) |
| 2 | Bibliothèque juridique (Code, Statut) avec traçabilité complète | Phase 1 | **Client réalisé** (consultation, recherche, renvois, favoris, notes, historique) ; reste l'historique des versions dans le paquet |
| 3 | Nomenclature, tarifs, référentiel fiscal, moteur de calcul | Phase 1 ; validation experte du TEC | TEC importé (« À vérifier ») et consultable ; moteur à faire |
| 4 | Modules professionnels | Phase 2 ; textes d'application | Partiellement réalisable (voir ci-dessous) |
| 5 | Formation et assistant IA | Phase 2 ; choix du fournisseur IA | — |
| 6 | Administration, validation, publication, synchronisation | Phases 1 et 2 | — |
| 7 | Qualification : tests complets, sécurité, performances | Appareils de référence | — |
| 8 | Distribution : APK, AAB, iOS, Windows, Web, backend | Comptes de publication, hébergement | — |

## Phase 1 — Fondations

- Dépôt Git, conventions, `ARCHITECTURE.md`, `DATABASE_SCHEMA.md`, `SECURITY.md`, `TEST_PLAN.md`.
- Backend FastAPI en couches : configuration, journalisation, erreurs normalisées, pagination, limitation des requêtes, OpenAPI.
- PostgreSQL et Alembic : tables utilisateurs, rôles, permissions, documents, articles, versions, renvois, sources, pages, audit, paramètres.
- Authentification : Argon2id, jetons d'accès courts, rotation des jetons de rafraîchissement, limitation des tentatives ; MFA prévue pour les administrateurs.
- Client : squelette multiplateforme, design system (charte du §7.1, modes clair et sombre, tailles de texte), navigation, base SQLite locale avec FTS5.
- CI : tests backend, analyse et tests client, compilations des plateformes disponibles.

## Phase 2 — Bibliothèque juridique

- Réextraction du Code avec pages PDF et imprimées, statut « Importé », version 2015.
- Statut avec statut « À vérifier » et notes éditoriales sur les articles 3, 8 et 41.
- Paquet de données SQLite versionné, avec empreinte, téléchargeable par le client.
- Écrans : bibliothèque, consultation d'article (source, référence, version, date, page), document original, recherche FTS5, renvois, favoris, notes, historique.
- Portage de toutes les fonctionnalités V1 avec tests de non-régression.

## Phase 3 — Nomenclature et fiscalité

- Réalisable sans document : modèle de données tarifaire et fiscal, moteur de calcul en arithmétique décimale, gestion des dépendances, des arrondis, des règles expirées et contradictoires, blocage des calculs incomplets, tests du §17.1 sur des règles de démonstration étiquetées.
- Fait en phase 1 bis : import du TEC SH 2022 (6 379 lignes, 9 valeurs par ligne, notes de chapitres), API de consultation et de recherche, paquet hors ligne.
- Fait le 21 décembre 2026 : notes circulaires N°000001/2024 (4 annexes, 151 taux) et N°000016/2024 (redevance informatique) en règles datées ; arrêté A/2020/517 (81 régimes, 125 codes additionnels, 475 régimes fiscaux) ; 16 règles sourcées « À vérifier » ; moteur de calcul identique en Python et en Dart (décisions D-020 et D-021) ; API (`/fiscalite/*`, `/calculations`) ; paquet 2026.12.3 au schéma 4 ; calculateur hors connexion dans l'application (simulations enregistrées, export CSV). La note N°000005/2024 décrit une procédure d'exportation, sans taux : elle relève de la phase 4.
- Reste : cas de référence validés (bulletins de liquidation SYDONIA réels, annoncés par le propriétaire du projet) ; relecture et validation experte des règles et des taux (dont 23 discordances catégorie/DD) ; assiette des accises et sigles AC et Us ; règles en vigueur après 2024 pour la TAI et la TCP ; CGI en vigueur (manquant) ; valeur en douane complète (art. 30 à 37) ; taux de change BCRG (saisi à la main) ; exports PDF et Excel du calcul.

## Phase 4 — Modules professionnels

Réalisables à partir des textes disponibles : régimes douaniers (Titre VI du Code), contentieux (Titre XI), valeur en douane (art. 30 et suivants), prohibitions (principes, chapitre VI du Titre premier), dictionnaire (28 définitions de l'art. 1er), Statut par thèmes, grades et conditions d'accès (Statut), modèles de documents marqués non officiels.

Bloqués jusqu'à réception des documents : procédures détaillées, SYDONIA, GUCEG, exonérations, annuaire, concordance des grades.

## Phase 5 — Formation et assistant IA

- Cours, fiches, QCM et études de cas liés aux articles ; suivi de progression.
- Index lexical (FTS5) et sémantique ; connecteurs configurables (Claude, OpenAI, Gemini, Ollama) ; citations obligatoires ; repli sur la recherche locale ; aucun calcul fiscal par le modèle ; défense contre les instructions contenues dans les documents.

## Phase 6 — Administration

Utilisateurs, rôles, import, validation à deux personnes (édition, validation, publication séparées), versions, notifications, journaux, sauvegarde et restauration, statistiques, synchronisation différentielle.

## Phases 7 et 8

Tests complets, audit de sécurité, mesures de performance sur appareils de gamme moyenne, puis compilation et publication sur chaque plateforme.
