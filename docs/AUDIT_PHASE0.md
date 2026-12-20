# Rapport d'audit — Phase 0

**Projet :** DOUANE GUINÉE PRO V5.0
**Date :** 20 décembre 2026
**Périmètre :** répertoire de travail, version existante (V1 « Douanes GN »), documents sources, environnement de réalisation.

---

## 1. Synthèse

| Constat | Conséquence |
|---|---|
| Une V1 fonctionnelle existe : consultation hors ligne du Code des douanes (467 articles) et du Statut particulier (63 articles) sur Web, Android, iOS et Windows. | Elle couvre une partie des modules 01, 02, 03 et 25. Elle est sauvegardée intacte dans `legacy/v1-douanes-gn/` et sert de référence de non-régression. |
| Deux documents sources seulement sont disponibles sur les quatorze cités au §4. | Les modules tarifaires et fiscaux (05 à 10, 18) ne peuvent pas recevoir de données réelles. Le moteur peut être construit et testé, mais aucun taux ne sera saisi sans texte. |
| Le texte du Code extrait correspond mot pour mot au PDF (45 548 mots, 0 écart). | Les données juridiques du Code sont fiables. Il leur manque la traçabilité exigée : pages d'origine, statut, version et dates. |
| Le Statut provient d'un scan. Il a été transcrit par OCR puis relu par l'assistant, mais pas encore par une personne habilitée. | Statut « À vérifier ». Trois points du texte sont à signaler sans les trancher. |
| Flutter, le SDK Android et les dépôts Maven/Gradle ne sont pas téléchargeables depuis l'environnement de réalisation. iOS exige un Mac. | Aucune compilation mobile n'est possible ici en l'état. Il faut autoriser des domaines réseau ou passer par une intégration continue (GitHub Actions). |
| Python, FastAPI, SQLAlchemy, Alembic, Argon2, PostgreSQL 16 et SQLite 3.53 avec FTS5 sont disponibles et testés. | Le backend et la base de données peuvent être réalisés et testés ici dès la phase 1. |

---

## 2. Inventaire du répertoire

| Élément | Emplacement | Contenu |
|---|---|---|
| Cahier des charges | `CAHIER_DES_CHARGES.md` | Copie du document fourni (1 447 lignes). |
| Documents officiels | `documents/official/` | 2 PDF et leurs empreintes SHA-256 (`SHA256SUMS`). |
| Version existante | `legacy/v1-douanes-gn/` | Projet V1 complet : `www/`, `android/`, `ios/`, `windows/`, `outils/`, `assets/`, flux CI Android. |
| Données extraites | `data/extracted/` | `code_douanes.json` (arbre Titre > … > Article), `statut_particulier.json`. |
| Données brutes | `data/raw/statut_ocr/` | Sortie OCR brute du Statut, une page par fichier (16 fichiers). |
| Scripts d'import | `scripts/import/` | Extraction du Code depuis le PDF ; transcription du Statut. |
| Scripts de validation | `scripts/validation/` | Contrôle d'intégrité des données juridiques. |
| Rapports | `data/exports/` | `rapport_integrite_phase0.md` et `.json`. |

## 3. Technologies de la V1

| Couche | Technologie | Remarque |
|---|---|---|
| Interface | HTML, CSS et JavaScript sans framework, fichier unique de 675 Ko | Données et polices intégrées. Aucune dépendance à l'exécution. |
| Hors ligne | Service worker (PWA) et stockage `localStorage` | Données intégrées au fichier, donc disponibles hors ligne dès l'installation. |
| Android et iOS | Capacitor 7 (plugins App, Share, StatusBar, SplashScreen) | Projets générés. Non compilés ici (prérequis réseau absents). |
| Windows | Electron 33 | Compilé et testé ici (lancement et rendu vérifiés sous Linux avec le même code). Exécutable non signé. |
| Recherche | Parcours linéaire en JavaScript, insensible aux accents | Suffisant pour 530 articles. Ne passera pas à l'échelle des nomenclatures (plusieurs milliers de lignes). |
| Données | JSON statique produit par des scripts Python (PyMuPDF, Tesseract) | Pas de base de données, pas de versions, pas de statut de validation. |
| Backend | Aucun | Pas de comptes, pas de synchronisation, pas d'administration. |

## 4. Fonctionnalités de la V1 et correspondance avec le cahier des charges

| Fonctionnalité V1 | Module(s) | Couverture |
|---|---|---|
| Sommaire hiérarchique du Code et du Statut | 02, 03 | Partielle : pas de niveau « livre » (absent du Code), pas de classement thématique du Statut. |
| Accès par numéro d'article (y compris « 356 bis ») | 02 | Conforme. |
| Recherche plein texte, insensible aux accents, avec surlignage | 02, 06 (recherche globale) | Conforme pour les deux textes. Pas de FTS5. |
| Renvois cliquables entre articles | 02 | Conforme dans un même texte. Pas de table `legal_references`. |
| Favoris, notes personnelles, historique, export des notes | 25 | Partielle : stockage local seulement, pas de dossiers ni de synchronisation. |
| Copie et partage d'un article | 02 | Conforme. |
| Mode clair et sombre, taille du texte, navigation clavier, mise en page responsive | §7.2 | Conforme. Accessibilité non auditée formellement. |
| Tableau d'accueil : accès direct, dernières consultations | 01 | Partielle. |
| Source, référence, version et date affichées par article | 02 (§282) | **Absente** : seule la référence de la loi apparaît en en-tête. |
| Consultation du document original | 02 | **Absente.** |

## 5. Documents sources (§4)

| Document attendu | État |
|---|---|
| Code des douanes de la République de Guinée | **Disponible** : PDF numérique, 200 pages, Loi L/2015/007/1 du 25 mai 2015. |
| Statut particulier des fonctionnaires des douanes | **Disponible** : PDF scanné, 16 pages, Loi L/2019/0057/AN adoptée le 30 décembre 2019. |
| Note circulaire N°000001/MB/DGD/SC/DU du 3 janvier 2024 (TEC) | Manquant |
| Tarif extérieur commun de la CEDEAO | Manquant |
| Nomenclature du Système harmonisé | Manquant |
| Lois de finances applicables | Manquant |
| Code général des impôts | Manquant |
| Textes relatifs aux exonérations | Manquant |
| Décrets, arrêtés, circulaires et instructions douanières (dont l'arrêté de concordance des grades prévu à l'article 3 du Statut) | Manquant |
| Documents relatifs aux codes additionnels | Manquant |
| Guides SYDONIA World | Manquant |
| Documents du guichet unique (GUCEG) | Manquant |
| Annuaire des structures douanières | Manquant |

Détail, empreintes et méthodes d'extraction : `DATA_SOURCES.md`.

## 6. Contrôle des données

Résultat complet : `data/exports/rapport_integrite_phase0.md`.

- **Code** : 467 articles (1 à 466 et 356 bis), aucun numéro manquant, aucun doublon, aucun article vide. Les nombres de titres (13), chapitres (57), sections et sous-chapitres (90), sous-sections (4), paragraphes (67) et subdivisions (24) correspondent à la table des matières. Le texte concorde mot pour mot avec le PDF.
- **Statut** : 63 articles en 9 chapitres, numérotation continue.

### Anomalies relevées

| Document | Gravité | Constat |
|---|---|---|
| Code | Majeure | Les pages d'origine ne sont pas conservées dans les données (exigé au §4.1 et au §10). |
| Code et Statut | Majeure | Aucune métadonnée réglementaire par article : statut, version, date d'entrée en vigueur, validation (§10). |
| Statut | Majeure | Transcription d'un scan non relue par une personne habilitée. |
| Statut | À vérifier | L'article 8 annonce « six (06) grades et un (01), à titre exceptionnel », alors que l'article 2 énumère 14 grades répartis en 4 corps. |
| Statut | À vérifier | L'article 41 renvoie aux sanctions « prévues à l'Article 37 » ; elles figurent à l'article 38. |
| Statut | À vérifier | L'article 3 renvoie la concordance des grades civils et militaires à un arrêté conjoint qui n'a pas été fourni. |
| Statut | Mineure | Numéro de loi et date d'adoption lus sur des tampons. Dates de promulgation et de publication au Journal officiel inconnues. |
| Code | Mineure | Coquilles du source conservées et deux libellés d'article irréguliers interprétés (« Article 347 1 : », « Article 434 ; »). |
| Code | Information | Le Code n'a pas de « livres » : la navigation par livre (module 02) restera vide pour ce texte. |
| V1 | Majeure | Le nom « Douanes GN » et l'identifiant `gn.douanes.textes` peuvent laisser croire à un service officiel, ce qu'interdit le §2. |

Aucune de ces anomalies n'a été corrigée en phase 0 : l'audit ne modifie pas l'existant.

## 7. Faisabilité dans l'environnement de réalisation

Commandes réellement exécutées et résultats : `PROGRESS.md`, section « Commandes exécutées ».

| Outil | État | Conséquence |
|---|---|---|
| Node.js 22, npm | Disponible | Outillage web, Capacitor et Electron utilisables. |
| Python 3.13, FastAPI 0.168, SQLAlchemy 2.1, Alembic 1.20, Pydantic, argon2-cffi, PyJWT, pytest | Installés et importés | Backend réalisable et testable ici. |
| PostgreSQL 16 (binaires `initdb`, `postgres`, `pg_ctl`) | Présent | Base de données réelle utilisable pour les tests d'intégration. |
| SQLite 3.53 avec FTS5 | Vérifié | Recherche plein texte locale réalisable. |
| GitHub (clonage) | Accessible | Intégration continue GitHub Actions envisageable. |
| Flutter SDK | **Échec** | Le dépôt Flutter se clone, mais le SDK Dart (hébergé sur les serveurs de stockage de Google) n'a pas pu être téléchargé. |
| SDK Android, Gradle, dépôts Maven | **Refusés par le réseau** | APK et AAB impossibles à compiler ici. |
| macOS et Xcode | **Indisponibles** | Compilation iOS impossible ici, quelle que soit la technologie. |
| Windows | Partiel | Une application Electron se compile depuis Linux (fait en V1). Un installeur NSIS exige Wine (absent). Une application Flutter Windows exige une machine Windows. |
| Docker | Client présent | Démon et accès au registre d'images non vérifiés. |

### Deux voies pour compiler réellement

1. **Autoriser des domaines réseau** dans les réglages du compte claude.ai (Réglages > Capacités) : serveurs de stockage Google pour Flutter, pub.dev, dl.google.com, maven.google.com, services.gradle.org, repo.maven.apache.org. Flutter (tests, Web) et Android (APK, AAB) deviennent alors compilables ici.
2. **Connecter un dépôt GitHub** à cette session : les compilations Android, iOS (exécuteurs macOS), Windows (exécuteurs Windows) et Web tournent sur GitHub Actions, et leurs résultats peuvent être vérifiés depuis ici. C'est la seule voie pour iOS et pour un installeur Windows signé, et elle reste nécessaire même si la voie 1 est ouverte.

## 8. Écarts majeurs entre la V1 et le cahier des charges

1. Pas de backend, de comptes, de rôles, d'administration ni de synchronisation (§6.2, §11, §13, §14, modules 25 et 26).
2. Pas de base de données locale (SQLite/Drift) ni de paquets de données versionnés (§12).
3. Pas de traçabilité réglementaire : pages, statuts, versions, dates, historique (§10).
4. Aucun contenu tarifaire, fiscal, procédural ou pédagogique (modules 04 à 24), faute de documents pour la plupart.
5. Technologie cliente différente de celle préconisée (HTML/JavaScript au lieu de Flutter).
6. Pas de tests automatisés versionnés dans le dépôt.

## 9. Ce qui est réalisable avec les seuls documents disponibles

Le Code et le Statut suffisent pour alimenter, à partir de leur texte et sans rien inventer :

| Module | Contenu tiré des textes disponibles |
|---|---|
| 03 Statut, par thèmes | Recrutement (art. 11 à 16), carrière (17 à 21), droits et devoirs (22 à 32), avantages (33 à 36), discipline (37 à 44), positions (45 à 53), cessation (54, 55). |
| 04 Grades et carrières | Corps, grades et hiérarchies A, B, C (art. 2, 4 à 6), conditions d'accès (11 à 14), avancement (20, 21). La concordance avec les grades militaires reste « non disponible » (art. 3). |
| 11 Régimes douaniers | Titre VI du Code : acquits-à-caution, cabotage, transit, transbordement, entrepôts, usines exercées, admission temporaire, exportation temporaire, drawback, zones franches. |
| 12 Valeur en douane | Art. 30 et suivants du Code (valeur transactionnelle, méthodes alternatives). Les Incoterms et la conversion des devises demandent d'autres sources. |
| 16 Contentieux | Titre XI du Code : infractions, contraventions (5 classes), délits (3 classes), contrebande, procès-verbaux, saisies, transaction, prescription, juridictions. |
| 17 Prohibitions | Chapitre VI du Titre premier (principes généraux). Les listes de produits demandent d'autres textes. |
| 21 Dictionnaire | Les 28 définitions de l'article 1er du Code. |

Le moteur fiscal (module 09) peut être construit et couvert par des tests sur des règles de démonstration étiquetées comme telles. Il ne produira aucune estimation réelle avant l'arrivée du TEC, de la circulaire de 2024 et des lois de finances.

## 10. Risques

| Risque | Niveau | Mesure |
|---|---|---|
| Données tarifaires et fiscales absentes | Élevé | Demander les documents. Moteur livré sans taux réels, calculs bloqués avec un message explicite. |
| Compilations mobiles impossibles dans l'environnement actuel | Élevé | Autoriser des domaines ou connecter un dépôt GitHub (section 7). |
| Confusion avec un service officiel | Moyen | Renommer, mention « application non officielle », identifiants neutres (§2). |
| Erreur de transcription dans le Statut | Moyen | Statut « À vérifier » jusqu'à une relecture humaine. |
| Envoi de textes à une IA externe sans autorisation (module 23) | Moyen | Connecteur IA désactivé par défaut, recherche locale en repli, choix du fournisseur par l'administrateur (§13). |
| Ampleur du projet (26 modules, 4 plateformes, backend) | Élevé | Livraison par phases, chacune testée et documentée dans `PROGRESS.md`. |

## 11. Plan de migration

1. **Geler la V1** dans `legacy/v1-douanes-gn/`. Elle reste la référence de non-régression : chaque fonctionnalité de la section 4 devra exister dans la V5 avec un test.
2. **Reprendre le pipeline de données** dans `scripts/import/`, avec page d'origine, statut et version pour chaque article, puis produire un paquet de données SQLite versionné et signé par empreinte.
3. **Créer le backend** (FastAPI, PostgreSQL, Alembic) et le schéma du §9 en commençant par les tables juridiques, les utilisateurs, les rôles et l'audit.
4. **Créer le client V5** dans `apps/mobile_desktop_web/` avec la technologie retenue, puis porter les fonctionnalités de la V1 avant d'en ajouter.
5. **Renommer** l'application en DOUANE GUINÉE PRO avec un identifiant neutre.

## 12. Décisions attendues

1. Fourniture des documents manquants (section 5).
2. Technologie cliente : Flutter, comme le préconise le cahier des charges, ou évolution de la V1 web.
3. Voie de compilation : domaines réseau autorisés, dépôt GitHub connecté, ou les deux.
