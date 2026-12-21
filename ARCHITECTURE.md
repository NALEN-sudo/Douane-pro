# Architecture

## 1. Vue d'ensemble

```
            ┌──────────────────────────────────────────────┐
            │ Client Flutter (Android, iOS, Windows, Web)  │
            │  Presentation : écrans Material 3, GoRouter  │
            │  Application  : contrôleurs Riverpod         │
            │  Domain       : entités, règles, moteur      │
            │  Data         : Drift / SQLite + FTS5 local  │
            └───────────────┬──────────────────────────────┘
       paquets de données   │  API REST /api/v1 (HTTPS)
       versionnés (SQLite)  │
            ┌───────────────┴──────────────────────────────┐
            │ Backend FastAPI                              │
            │  api/          routeurs, validation Pydantic │
            │  services/     cas d'usage                   │
            │  repositories/ accès aux données             │
            │  models/       tables SQLAlchemy             │
            │  security/     mots de passe, jetons, RBAC   │
            │  fiscal_engine/ moteur pur, sans dépendance  │
            │  ai/           connecteurs IA, RAG           │
            └───────────────┬──────────────────────────────┘
                            │
                     PostgreSQL 16 (+ Redis en production)
```

La logique métier (moteur fiscal, règles de carrière, versions juridiques) ne dépend ni de l'interface ni du framework web : elle s'exécute et se teste seule.

## 2. Décisions

Chaque décision est numérotée ; une décision remplacée reste dans ce fichier avec la mention « remplacée par ».

### D-001 — Client Flutter (20 décembre 2026)

Flutter et Dart, Material 3, Riverpod, GoRouter, Drift sur SQLite. Choix du cahier des charges (§6.1), confirmé par le porteur du projet.
- Android, iOS, Windows : `sqlite3_flutter_libs` (SQLite natif avec FTS5).
- Web : Drift en WebAssembly (`sqlite3.wasm`), stockage OPFS ou IndexedDB. La présence de FTS5 dans la build WebAssembly sera vérifiée en CI ; à défaut, la recherche Web passera par un index de repli documenté.
- La V1 HTML/JavaScript reste gelée dans `legacy/` ; chacune de ses fonctions doit être reprise avec un test.

### D-002 — Compilation sur GitHub Actions (20 décembre 2026)

L'environnement de réalisation ne peut pas télécharger le SDK Flutter ni les outils Android, et n'a pas de macOS. Les compilations passent par GitHub Actions : Ubuntu (tests, Android APK et AAB, Web), Windows (application Windows), macOS (iOS non signé). Les résultats de CI font foi : aucune compilation n'est déclarée réussie sans exécution.

### D-003 — Backend FastAPI, PostgreSQL, SQLAlchemy 2, Alembic

Pilote psycopg 3. Sessions synchrones (charge modeste, code plus simple à auditer). Toute modification de schéma passe par une migration Alembic ; aucune création de tables par le code applicatif.

### D-004 — Versions juridiques

- `legal_articles` porte l'identité stable d'un article (document, numéro, position dans la structure).
- `legal_versions` porte chaque version du texte, avec dates d'effet, statut, pages d'origine et validation.
- Une nouvelle rédaction ajoute une version et clôt la précédente : rien n'est supprimé (§10).
- « À une date » : version dont `valid_from` ≤ date < `valid_to` ; une date d'effet inconnue reste vide, elle n'est jamais devinée.
- La structure (titres, chapitres, sections…) est dans `legal_nodes`, table ajoutée au schéma du §9 car le cahier n'en prévoit pas.

### D-005 — Consultation pendant la constitution des données

Tant qu'aucun expert n'a validé les textes, ils restent consultables avec leur statut affiché (« Importé » pour le Code, « À vérifier » pour le Statut). Ils ne sont jamais présentés comme validés. Les statuts « Brouillon » et « Archivé » ne sont pas servis par l'API publique.

### D-006 — Recherche

- Serveur : PostgreSQL, configuration `fr_unaccent` (dictionnaire français et suppression des accents), colonne `tsvector` générée et index GIN, extraits surlignés par `ts_headline`.
- Client : FTS5 dans le paquet de données hors ligne.
- Un numéro d'article (« 59 », « art. 356 bis ») ouvre directement l'article.

### D-007 — Authentification

- Mots de passe : Argon2id (`argon2-cffi`).
- Jeton d'accès JWT HS256, durée 15 minutes, secret en variable d'environnement.
- Jeton de rafraîchissement opaque, aléatoire, stocké haché (SHA-256), **rotation à chaque usage** ; la réutilisation d'un jeton déjà tourné révoque toute la famille et est journalisée.
- Limitation des tentatives de connexion par compte et par adresse IP.
- MFA (TOTP) pour les administrateurs : champs prévus en phase 1, activation en phase 6.

### D-008 — Rôles

Les huit profils du §14, chacun avec un ensemble de permissions nommées (`legal.read`, `legal.edit`, `legal.validate`, `legal.publish`, `audit.read`, `users.manage`…). Les contrôles sont faits côté serveur. Édition, validation et publication sont des permissions distinctes.

### D-009 — Données hors ligne

Paquets SQLite versionnés produits par `scripts/export/build_data_pack.py` : tables de lecture et index FTS5, manifeste JSON (version, date, empreinte SHA-256, taille, contenu). Le client garde le paquet précédent pour revenir en arrière en cas d'échec de vérification. Un premier paquet est embarqué dans l'application.

### D-010 — Nom et identifiants

Nom affiché : DOUANE GUINÉE PRO, avec la mention « Application non officielle ». Identifiant d'application : `com.douaneguineepro.app` (à remplacer par un identifiant du domaine de l'éditeur avant publication). L'identifiant `gn.douanes.textes` de la V1 est abandonné car il pouvait suggérer un service de l'État.

### D-011 — Assistant IA

Adaptateur indépendant du fournisseur (Claude, OpenAI, Gemini, Ollama), **désactivé par défaut**. Aucun document n'est envoyé à un service externe sans activation par un administrateur. Le modèle cite ses sources et ne calcule jamais de droits : il appelle le moteur fiscal.

### D-012 — Montants

`decimal.Decimal` côté serveur, type décimal équivalent côté client ; arrondis explicites et documentés par règle. Aucun flottant binaire pour un montant.

### D-013 — Bibliothèque documentaire et droits de reproduction

Chaque source téléchargée devient une fiche de `legal_documents` (catégorie `bibliotheque`) avec son fichier (`source_files`, empreinte) et, si sa reproduction est permise, le texte de chaque page (`source_pages.text`, index plein texte `fr_unaccent`). La colonne `rights` distingue `texte_officiel`, `texte_juridique_international` et `reference_seulement`. Une publication sous droits réservés (OMD) n'a ni texte en base, ni texte dans le paquet, ni fichier dans le dépôt : seulement sa fiche et son lien. L'API refuse la lecture d'une telle page (403 `reproduction_reserved`). Les fiches de bibliothèque ne se mêlent pas aux textes structurés (`category = 'texte'`).

### D-014 — Tarif

Tables `tariff_versions`, `hs_sections`, `hs_chapters`, `hs_codes` (positions et lignes, code en texte), `tax_types`, `national_tariffs`. Chaque valeur garde le texte imprimé (`printed_value`). Le taux numérique (`rate_percent`, numeric) n'est rempli que si la source l'exprime en pourcentage (« 2% ») ou si un texte le définit comme tel (colonne DD : arrêté d'application du TEC, art. 8). Une valeur sans unité (accise « 334 ») reste en texte, avec une note. « ex » devient `exempt = true`. ~~Le moteur de calcul (phase 3) ne s'appuiera que sur des valeurs « Validé ».~~ Remplacé par D-020 (21 décembre 2026).

### D-015 — Versions issues d'une consolidation

Une nouvelle version n'est créée que lorsque la source signale explicitement la modification (mention « (L.F.2017) »). Elle porte son propre fichier source et sa page ; sa date d'effet reste vide si la source ne la donne pas ; elle devient la version courante avec le statut « À vérifier ». Les autres divergences entre éditions donnent une note de vérification sur la version existante, sans choisir entre les textes. L'historique reste consultable (`GET /legal/articles/{id}?version=`).

### D-016 — Client : Material séparé du framework

Depuis Flutter 3.47, la bibliothèque Material est publiée à part (`package:material_ui`) et `package:flutter/material.dart` est dépréciée. Le client importe `material_ui` partout (y compris pour les traductions françaises, `GlobalMaterialLocalizations.delegates`) ; les deux bibliothèques ne doivent pas être mélangées, leurs thèmes étant distincts. Versions retenues à l'exécution n° 3 : Flutter 3.50.3, material_ui 1.14.0, flutter_riverpod 3.5.0, go_router 18.2.1, drift 2.36.0, sqlite3 3.9.3.

Données : le paquet est lu avec `package:sqlite3` (lecture seule, requêtes SQL directes, FTS5) ; la base personnelle (favoris, notes, historique, réglages) utilise drift. Les deux s'appuient sur la même bibliothèque SQLite, fournie par les « build hooks » de `sqlite3` (natif) ou par `sqlite3.wasm` (Web).

### D-017 — Dossiers de plate-forme générés

Les dossiers `android/`, `ios/`, `windows/` et `web/` ne sont pas versionnés. Ils sont produits par `flutter create` (modèles de la version de Flutter utilisée), puis `tool/configurer_plateformes.py` applique le nom affiché, l'identifiant `com.douaneguineepro.app`, les couleurs de lancement, les métadonnées Web, l'ouverture des liens https sous Android et les icônes, dessinées par le script. Le script échoue si un modèle change au point qu'un réglage ne trouve plus sa place. Raisons : le dépôt reste en texte (le connecteur GitHub n'envoie pas de fichiers binaires) et une montée de version de Flutter régénère des modèles cohérents.

### D-018 — Polices

Source Sans 3 (interface) et Source Serif 4 (textes juridiques, titres), licence OFL. `tool/preparer_polices.py` télécharge les fichiers des versions publiées par Adobe (étiquettes `3.052R` et `4.005R`), contrôle leur SHA-256 et les réduit aux caractères latins utiles au français. Les licences sont versionnées et affichées dans « Licences des composants ».

### D-019 — Journal de la CI

Chaque tâche du workflow `flutter.yml` journalise ses étapes (`tool/ci.sh`). Une dernière tâche rassemble les journaux, `pubspec.lock` et les captures d'écran produites par les tests, et les publie, en remplaçant la version précédente, sur la branche `ci-journal` (jeton de l'exécution, droit `contents: write` limité à cette tâche, rien sur les demandes de fusion). Les journaux d'Actions ne sont lisibles qu'avec une session GitHub ; la branche permet de les relire et de vérifier une compilation sans y avoir accès. Elle ne contient aucun secret.

### D-020 — Calcul avec des règles « À vérifier » (remplace la dernière phrase de D-014)

Décision du propriétaire du projet, 21 décembre 2026 (choix « Calculer avec avertissement »). Aucune règle fiscale n'est encore validée par un expert ; attendre cette validation empêcherait tout calcul. Le moteur calcule donc avec les règles réunies depuis les textes, à ces conditions :
- chaque règle (`fiscal_rules`) porte sa source (document, référence, page), son statut (« À vérifier ») et, quand l'assiette n'est écrite dans aucun texte, l'interprétation retenue (`interpretation`) ; chaque montant affiché renvoie à sa règle ;
- le résultat porte `estimation: true` et, tant qu'une règle utilisée n'est pas « Validé », `estimation_non_validee: true` ; l'application affiche « Estimation, pas une liquidation officielle » ;
- une taxe dont l'assiette n'est donnée par aucun texte (accises) n'est pas calculée : le droit figure dans `non_calcules` et le résultat est « incomplet » (module 08 : « Ne pas appliquer automatiquement une taxe dont le fondement juridique n'est pas confirmé ») ;
- une règle hors de sa période (TAI et TCP, prévues pour 2024) donne « règle expirée » et un résultat incomplet ; deux règles de même priorité et de taux différents donnent « règles contradictoires » ;
- une donnée d'entrée inutilisable (code inconnu, taux de change manquant, montant invalide, régime particulier) bloque l'article.

Les règles sont choisies à la date de la déclaration ; la priorité la plus haute l'emporte (une note circulaire, priorité 20, prime sur le tarif imprimé, priorité 10). Chaque droit est arrondi au franc inférieur, par article (Code des douanes, art. 154). Valeur en douane simplifiée : (FOB + fret + assurance + autres frais) × taux de change saisi (art. 38), avec un avertissement. Les droits dus pour un régime et un code additionnel viennent de l'arrêté A/2020/517 (annexe C).

### D-021 — Même moteur côté serveur et côté client

Le calcul doit fonctionner hors connexion. L'algorithme est donc écrit deux fois, en Python (`backend/app/fiscal_engine/moteur.py`, `decimal.Decimal`) et en Dart (`apps/mobile_desktop_web/lib/calcul/moteur.dart`, type `Decimal` exact sur `BigInt`). Les deux produisent le même JSON (mêmes clés, mêmes nombres en écriture canonique) et sont contrôlés par les mêmes cas : `data/fixtures/calculs/cas_reference.json`, lu par `backend/tests/test_fiscal.py` (base PostgreSQL) et par `test/moteur_test.dart` (paquet hors connexion). Toute modification du moteur se fait des deux côtés et passe par ces cas. Le référentiel (règles, taux par ligne, régimes fiscaux) arrive au client dans le paquet de données (schéma 4).

