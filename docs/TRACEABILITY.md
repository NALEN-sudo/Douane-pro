# Matrice de traçabilité

Relie chaque exigence du cahier des charges à son implémentation et à ses tests. Mise à jour à la fin de chaque phase.

**État :** Fait (implémenté et testé), Partiel (V1 ou implémentation incomplète), À faire, Bloqué-D (document manquant), Bloqué-P (prérequis technique ou décision manquant).

Dernière mise à jour : phase 3 (référentiel fiscal et calculateur), 21 décembre 2026.

## Données et documents

| ID | Exigence | § | État | Implémentation actuelle | Phase | Test prévu | Blocage |
|---|---|---|---|---|---|---|---|
| D-01 | Lire PDF, Word, Excel, CSV, JSON | 4.1 | Partiel | PDF numérique et scanné traités (scripts V1) | 2, 3 | Import d'un fichier de chaque format | — |
| D-02 | OCR des documents numérisés | 4.1 | Partiel | Tesseract `fra` utilisé pour le Statut | 2 | Score de confiance par page | — |
| D-03 | Détecter titres, livres, chapitres, sections, articles | 4.1 | Fait (Code) | `scripts/import/parse_code_douanes.py` | 2 | Comptes contre la table des matières | — |
| D-04 | Reconstituer les tableaux tarifaires | 4.1 | À faire | — | 3 | Lignes et colonnes contre l'original | Bloqué-D |
| D-05 | Détecter les doublons et données incomplètes | 4.1 | Partiel | Contrôle des numéros d'articles | 2 | Rapport d'import | — |
| D-06 | Conserver les pages originales | 4.1, 10 | Fait | Pages PDF et imprimées par article (Code et Statut), table `source_pages` | 1 | `test_article_traceability`, `test_statut_article_marked_to_verify_with_editorial_note` | — |
| D-07 | Rapport d'importation et soumission à validation | 4.1 | Partiel | Rapport JSON par import (`import_jobs`), rapport d'intégrité ; circuit de validation en phase 6 | 1, 6 | `test_import_reports` | — |
| D-08 | Statut « À vérifier » pour les données incertaines | 4.1, 10 | Fait | Statut stocké par document et par version ; notes éditoriales sur les articles 3, 8 et 41 du Statut | 1 | `test_documents_endpoint_exposes_status_and_source` | — |
| D-09 | Métadonnées réglementaires complètes par donnée | 10 | Partiel | Source, référence, pages, version, statut, dates (vides si inconnues), champs de validation ; auteur de validation renseigné en phase 6 | 1, 6 | `test_article_traceability` | Dates de promulgation inconnues |
| D-10 | Consulter les règles applicables à une date passée | 10 | Fait (textes) | Paramètre `at` de l'API ; sélection de version par période | 1 | `test_version_at_date` | — |
| D-11 | Historique conservé à chaque remplacement | 10 | Partiel | Modèle `legal_versions` sans suppression ; procédure de nouvelle version en phase 6 | 1, 6 | `test_reimport_same_source_is_noop` | — |

## Modules fonctionnels

| ID | Module | État | Implémentation actuelle | Phase | Test prévu | Blocage |
|---|---|---|---|---|---|---|
| M-01 | Tableau de bord | Fait (client) | Client V5 : recherche universelle, accès aux modules, dernières consultations, favoris, textes récents de la bibliothèque (par date de publication), version des données hors connexion ; mises à jour en ligne à venir avec la synchronisation | 2 | `tableau de bord` (widget_test), `textes récents` (parcours_test, paquet_test), capture `accueil-*` | — |
| M-02 | Code des douanes | Partiel | Client V5 : sommaire, accès par numéro, recherche, surlignage, renvois cliquables et « cité par », provenance (texte, version, statut, date, fichier, pages, empreinte), document original, note de vérification, copie, partage, favoris, notes, historique, recherche limitée au texte ouvert, hors connexion. API : historique avec lecture d'une version précise ; versions LF 2017 des art. 59 et 75 ; notes de vérification sur 19 articles. Historique des versions des articles affiché dans le client (paquet 2026.12.2, schéma 3, table `article_versions`) | 2 | `test_lf2017_version_of_article_59`, `test_article_traceability`, `test_build_pack` (historique), `article : texte, provenance…` (widget_test), `paquet_test`, `parcours_test` (historique de l'article 59) | Loi de finances 2017 |
| M-03 | Statut particulier par thèmes | Partiel | Client V5 : texte intégral par titres et chapitres, statut « À vérifier » et notes éditoriales ; présentation par thèmes à faire | 2, 4 | Chaque thème renvoie à des articles existants | Relecture humaine |
| M-04 | Grades et carrières | À faire | — | 4 | Grades = art. 2 ; aucune donnée sans référence | Arrêté de concordance (art. 3) |
| M-05 | Nomenclature tarifaire | Partiel (consultation) | API et client : 21 sections, 97 chapitres avec notes, 1 226 positions, 6 379 lignes, légende des colonnes ; recherche par code et par désignation ; fiche marchandise avec valeurs imprimées, taux décimaux, statut « À vérifier » | 3 | `test_tariff_extraction_matches_json`, `test_tariff_search_by_code_prefix`, `Tarif` (paquet_test), `fiche marchandise` (widget_test) | Validation experte |
| M-06 | Encyclopédie des marchandises | À faire | — | 3, 4 | Chaque fiche cite un code et une source | Bloqué-D |
| M-07 | Tarif extérieur commun | Partiel (API et client, « À vérifier ») | 7 droits et taxes par ligne avec valeur imprimée, taux décimal, exonération, note ; sigles sourcés. Phase 3 : taux datés de la note N°000001/2024 (DD 2024, TAI, TCP : 151 taux, priorité sur le tarif imprimé à partir du 1er janvier 2024), affichés sur la fiche marchandise (« Taux selon les textes datés ») et servis par `GET /tarif/codes/{code}/regles?date=` | 3 | `test_tariff_code_detail`, `test_specific_amount_is_not_a_rate`, `test_category_mismatch_is_flagged`, `test_circular_transcription_matches_tariff`, `test_api_dated_rates_for_a_line`, `depuis la fiche marchandise : taux datés…` (calculateur_test) | Validation experte des taux |
| M-08 | Fiscalité douanière (référentiel) | Partiel (« À vérifier ») | Types de taxes avec leurs textes ; LFI 2026 en bibliothèque. Phase 3 : 17 sigles, 16 règles datées (`fiscal_rules`) avec source, page, période, priorité, assiette et interprétation ; 81 régimes, 125 codes additionnels, 475 régimes fiscaux (arrêté A/2020/517) ; redevance informatique datée (note N°000016/2024) ; taxe sans fondement d'assiette jamais appliquée (accises) ; API `/fiscalite/*` ; paquet au schéma 4 | 3 | `test_tax_types_have_sources`, `test_import_report`, `test_reimport_is_noop`, `test_rules_have_sources_and_status`, `test_api_rules_and_regimes`, `test_build_pack` | CGI en vigueur manquant ; validation experte ; assiette des accises |
| M-09 | Calculateur douanier | Partiel (estimation « non validée ») | Moteur identique en Python et en Dart (D-020, D-021) : règles à la date de la déclaration, décimal exact, arrondi au franc inférieur (art. 154), TVA sur valeur en douane + droits (art. 12), taxes par poids et par quantité, franchises, règles expirées et contradictoires, résultat incomplet ou bloqué ; API `POST /calculations` (calcul enregistré pour un utilisateur connecté, recalcul) ; écran Calculateur hors connexion, simulations enregistrées, export CSV ; mention « Estimation, pas une liquidation officielle » | 3 | 14 cas communs (`data/fixtures/calculs/cas_reference.json`) : `test_reference_case` (serveur), `cas de référence` (moteur_test, client) ; `test_reference_cases_cover_section_17_1` ; règles de démonstration étiquetées : `test_demo_*`, `règles de démonstration` (moteur_test) ; `calculateur_test` | Cas de référence validés (bulletins SYDONIA réels) ; exports PDF et Excel ; valeur en douane complète |
| M-10 | Simulateur automobile | À faire | — | 4 | Cas de référence validés | Bloqué-D |
| M-11 | Régimes douaniers | Partiel (sources) | Arrêté 517/2020 (codification des régimes), textes AT, entrepôts : texte intégral recherchable | 4 | `test_library_search` | Fiches à rédiger et valider |
| M-12 | Origine et valeur en douane | À faire | — | 4 | Renvois aux art. 30 et suivants | Partiellement Bloqué-D |
| M-13 | Procédures douanières | À faire | — | 4 | Étapes sourcées | Bloqué-D (textes d'application) |
| M-14 | SYDONIA World (guide pédagogique) | À faire | — | 4 | Aucune donnée réelle confidentielle | Bloqué-D |
| M-15 | GUCEG | À faire | — | 4 | Liens vérifiés | Bloqué-D |
| M-16 | Contentieux | Partiel (sources) | Transaction, barème transactionnel, saisies, répartition, commission de recours : texte OCR recherchable | 4 | `test_library_page_and_reserved_rights` | Relecture de l'OCR |
| M-17 | Marchandises prohibées et réglementées | À faire | — | 4 | Distinction interdiction, restriction, autorisation | Partiellement Bloqué-D |
| M-18 | Exonérations | Partiel (sources) | Exonérations exceptionnelles, formulaires, décrets intrants et ONG : texte recherchable | 4 | Recherche bibliothèque | Fiches à rédiger et valider |
| M-19 | Documents administratifs (modèles) | À faire | — | 4 | Export PDF et Word, mention « non officiel » | — |
| M-20 | Formation | À faire | — | 5 | Chaque question liée à un article | — |
| M-21 | Dictionnaire douanier | Partiel | API et client : 28 définitions de l'article 1er du Code avec renvoi à l'article, filtre, recherche globale ; glossaire OMD exclu (droits réservés) | 4 | `test_glossary`, `Dictionnaire et bibliothèque` (paquet_test) | Autres définitions à sourcer |
| M-22 | Annuaire | À faire | — | 4 | Aucune coordonnée inventée | Bloqué-D |
| M-23 | Assistant IA (RAG) | À faire | — | 5 | Citations obligatoires, refus d'inventer un taux, résistance aux injections | Choix du fournisseur et clés |
| M-24 | Veille réglementaire | À faire | — | 6 | Rien publié sans validation | — |
| M-25 | Favoris et espace personnel | Partiel | Client V5 : favoris (articles, lignes tarifaires, documents, pages), notes, historique limité à 200 entrées, recherches récentes (30 au plus, effaçables), export des notes, dans une base drift locale (schéma 2, migration testée) ; dossiers et synchronisation à venir | 2, 6 | `utilisateur_test` (dont migration), widget_test, parcours_test | Compte utilisateur |
| M-26 | Administration | À faire | — | 6 | RBAC, journaux, sauvegarde et restauration | — |

## Architecture et exigences transverses

| ID | Exigence | § | État | Phase | Test prévu | Blocage |
|---|---|---|---|---|---|---|
| T-01 | Client Flutter, Riverpod, GoRouter, Drift, SQLite, FTS5 | 6.1 | Fait (phase 2) | 1 | Analyse sans problème, 65 tests, compilations Android, iOS, Windows et Web réussies (CI n° 3, `4a03d8e`). Phase 3 (client 0.7.0) : 148 tests, compilations réussies sur les 4 plates-formes (CI n° 16, `4091101`) | — |
| T-02 | Backend FastAPI, PostgreSQL, SQLAlchemy, Alembic, Pydantic | 6.2 | Fait (périmètre phases 1, 1 bis et 3) | `backend/` : API v1, 32 tables, 4 migrations, OpenAPI | 1 | 93 tests, couverture 96 % (Backend n° 4 et Docker n° 4 réussis, `abfc4cb`) | — |
| T-03 | Docker, Compose, Nginx, HTTPS, CI/CD, sauvegardes, supervision | 6.3 | Partiel | Dockerfile, `docker-compose.yml`, Nginx (HTTPS), sauvegardes chiffrées testées ; CI GitHub **exécutée** le 21 décembre 2026 sur le commit `99c367a` : Backend n° 1 et Docker n° 1 réussis | 1, 8 | Workflows `backend.yml` (tests et couverture ≥ 90 %) et `docker.yml` (image, migrations, import, API) | Nginx et supervision non testés en CI |
| T-04 | Architecture en couches (logique fiscale indépendante de l'interface) | 6.4 | Fait (moteur fiscal) | 1, 3 | `backend/app/fiscal_engine/` et `lib/calcul/` ne dépendent ni de la base ni de l'interface (protocole `Referentiel`) ; testés sans interface (`test_demo_*`, `moteur_test`, `decimal_test`) | — |
| T-05 | Charte graphique du §7.1 | 7.1 | Fait (client) | 1 | Contraste AA | Couleurs §7.1 appliquées au client V5 (clair et sombre) ; contraste calculé pour chaque paire de couleurs de la palette (toutes ≥ 4,5:1) et contrôlé sur 13 écrans en clair et en sombre (`accessibilite_test`, `textContrastGuideline`) |
| T-06 | Exigences ergonomiques | 7.2 | Partiel | 1, 2 | Clavier, petits écrans, chargement | Client V5 : téléphone, tablette, ordinateur ; Ctrl+K, Alt+←/→ ; taille du texte ; écran de chargement. Cibles tactiles d'au moins 48 points et éléments actifs nommés, contrôlés sur 13 écrans (`accessibilite_test`). Lecteur d'écran à essayer sur appareil |
| T-07 | 24 écrans principaux | 7.3 | Partiel (12 sur 24 : démarrage, présentation, tableau de bord, recherche, bibliothèque, consultation, nomenclature, fiche marchandise, favoris, historique, paramètres, calculateur avec ses simulations) | 1 à 6 | widget_test, calculateur_test, captures d'écran (branche `ci-journal`) | Écrans liés au compte et à l'administration : phases 4 à 6 |
| T-08 | Base relationnelle du §9 (60 tables) | 9 | Partiel (23 tables du §9 et 9 tables ajoutées) | Voir `DATABASE_SCHEMA.md` | 1 à 6 | `test_models_match_migrations`, `test_downgrade_then_upgrade_on_fresh_database` | — |
| T-09 | API REST versionnée du §11 | 11 | Partiel (7 points d'entrée du §11 sur 26, plus 24 complémentaires dont 6 pour le tarif, 1 pour le dictionnaire, 3 pour la bibliothèque, 6 pour le référentiel fiscal et 3 pour le calcul) | Du §11 : auth/register, auth/login, auth/refresh, legal/documents, legal/articles, legal/articles/{id}, search. Ajoutés : auth/logout, auth/me, legal/documents/{code}/structure, health, admin/audit-logs | 1 à 6 | Tests API | — |
| T-10 | Hors connexion : SQLite local, paquets versionnés, synchronisation différentielle, reprise, intégrité | 12 | Partiel | Paquet SQLite FTS5 (schéma 4 depuis 2026.12.3, avec le référentiel fiscal du calculateur hors connexion) fourni avec l'application, empreinte contrôlée à la préparation, copie par version ; reprise par requêtes Range (Nginx) ; téléchargement et synchronisation différentielle à venir | 1, 2, 6 | `test_build_pack`, `paquet_test` | — |
| T-11 | Sécurité OWASP ASVS et MASVS, Argon2id, MFA administrateurs | 13 | Partiel | Voir `SECURITY.md` §1 ; MFA en phase 6 | 1, 6, 7 | Tests de sécurité | — |
| T-12 | Rôles et autorisations | 14 | Partiel | 8 rôles, 11 permissions, contrôles serveur ; écrans d'administration en phase 6 | 1, 6 | `test_role_matrix_matches_specification`, `test_rbac_audit_logs` | — |
| T-13 | Performances (démarrage < 3 s, recherche < 500 ms, calcul < 1 s) | 15 | Partiel | 7 | Mesures sur appareil de référence | Recherche locale sur le paquet réel : 48 requêtes, 8 ms au plus sur la machine de la CI (`paquet_test`, `performances.txt` de la branche `ci-journal`) ; démarrage et mesures sur appareil à faire |
| T-14 | Couverture : 90 % moteur fiscal, 80 % logique métier | 17 | Partiel | Backend : 96 % (seuil CI 90 %), moteur fiscal 93 %, référentiel fiscal 98 % ; client : 72,8 % des lignes | 1 à 7 | Rapport de couverture | Couverture du moteur Dart à mesurer séparément |

## Livrables (§19)

| ID | Livrable | État | Blocage |
|---|---|---|---|
| L-01 | Code source complet | Partiel (backend et client V5 ; modules des phases 3 à 6 à venir) | — |
| L-02 | APK Android | Fait (essai) | APK release 65,5 Mo compilé par la CI ; signé avec la clé de débogage : installable pour essai, pas publiable |
| L-03 | AAB Android | À faire | Clé de signature de publication |
| L-04 | Projet iOS compilable | Fait | Compilé par la CI (macOS), non signé |
| L-05 | Version iOS signée | À faire | Compte Apple Developer |
| L-06 | Installateur Windows | Partiel (exécutable compilé par la CI ; installeur MSIX à faire) | Certificat de signature |
| L-07 | Application Web installable | Partiel (compilée par la CI, manifeste et icônes ; hébergement à décider) | Hébergement |
| L-08 à L-12 | Backend, base de données, scripts SQL, d'import et de migration | Partiel (backend phase 1, migrations, import juridique, sauvegarde) | — |
| L-13 à L-22 | Documentations, manuels, rapports, guides | Partiel (audit, intégrité) | — |
