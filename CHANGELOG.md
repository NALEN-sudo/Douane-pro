# Journal des modifications

Format : [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/). Versions : [SemVer](https://semver.org/lang/fr/).

## [Non publié]

### Ajouté — Préparation de Google Play (22 décembre 2026, publication en pause)
- Canal de distribution choisi à la compilation (`--dart-define=CANAL=play`, défaut `github`) : la version Google Play n'affiche ni bandeau ni recherche de mise à jour et ne télécharge aucun APK (règle de Google Play) ; dans les réglages, « Mises à jour » ouvre la fiche Google Play. Sans ce réglage, rien ne change : la version GitHub garde sa mise à jour intégrée.
- Politique de confidentialité (`POLITIQUE_CONFIDENTIALITE.md`), accessible depuis les réglages et l'écran d'inscription (dans la prochaine version publiée).
- Tests : `canal_distribution_test.dart`. CI Flutter n° 33 (`ee67958`) : 186 tests réussis, couverture 74,9 %, Android, Web, Windows et iOS réussis.
- Publication sur Google Play mise en pause à la demande du porteur du projet : la tâche CI du paquet `.aab` et l'option `CANAL_DISTRIBUTION=play` de `tool/configurer_plateformes.py` sont prêtes mais non envoyées (fichier de workflow protégé) ; aucun compte ni aucune application n'a été créé chez Google.

### Corrigé
- `fournisseurs.dart` : import manquant de la constante du canal (CI n° 32 en échec à la compilation, n° 33 réussie).

### Ajouté — Mise à jour depuis l'application, client 0.9.0 (22 décembre 2026)
- Au lancement (Android, Windows, iOS), l'application lit la description de la dernière version publiée (`releases/latest/download/version.json`) ; si elle est plus récente, un bandeau « Nouvelle version disponible » s'affiche sur le tableau de bord. Réglages : « Rechercher une mise à jour ».
- Android : « Télécharger et installer » choisit l'APK de l'architecture du téléphone (sinon l'universel), contrôle sa taille et son empreinte SHA-256, puis ouvre l'installateur d'Android (confirmation « Installer » toujours demandée par Android). Ailleurs, ou en cas d'échec : page de téléchargement. Permission `REQUEST_INSTALL_PACKAGES`.
- CI : tâche « Publication de la version Android » ; à chaque nouvelle version poussée sur `main`, si les tests et la compilation Android réussissent et que les APK sont signés par la clé permanente, création de la publication GitHub `v<version>` (3 APK et `version.json`, notes tirées de `apps/mobile_desktop_web/nouveautes.txt`).
- Première publication : [v0.9.0](https://github.com/NALEN-sudo/Douane-pro/releases/tag/v0.9.0) (CI Flutter n° 30, `ab0c20f` : 181 tests réussis, Android, Web et Windows réussis) ; tailles, empreintes et certificat des 3 APK vérifiés après téléchargement.

### Corrigé — client 0.9.0
- Tests de recherche de mise à jour : la réponse simulée était encodée en Latin-1 par le constructeur `http.Response` ; elle est désormais en UTF-8, comme celle de GitHub (CI n° 29 en échec, n° 30 réussie).

### Ajouté — Inscription facultative, client 0.8.0 (22 décembre 2026)
- Écran d'inscription au premier lancement (e-mail ou « Plus tard »), envoi au formulaire Google du projet avec un identifiant d'installation anonyme, la version et le système ; reprise automatique hors connexion ; « Mon inscription » dans les réglages ; permission Internet sur Android.

### Ajouté — Signature Android permanente (22 décembre 2026)
- APK signés par la clé permanente du projet (empreinte SHA-256 `2C:81:EE:A4:…:1B:0F:6E`), lue dans les secrets du dépôt : les versions suivantes s'installent par-dessus la précédente sans perdre les données. Empreinte de chaque APK contrôlée par la CI (Flutter n° 23, `e758e09` : 4 APK conformes).

### Ajouté — Auteur, droits et identité guinéenne, client 0.7.1 (21 décembre 2026)
- Mention « © 2026 NALEN KEITA. Tous droits réservés. » et contact (+224 622 26 02 00, appel en un toucher) : pied de page du tableau de bord, écran de démarrage, réglages, « À propos », page des licences, textes copiés, partagés et exportés (article, fiche marchandise, notes, calcul CSV et texte), propriétés du programme Windows, métadonnées Web, description et contact de l'API.
- Drapeau de la Guinée (rouge, jaune, vert, 3:2) dans l'en-tête du tableau de bord, sur l'écran de démarrage, dans « À propos » et la page des licences ; filet national renforcé ; bande tricolore de l'icône agrandie. Ni armoiries ni logo de l'administration : l'application reste non officielle.

### Corrigé — client 0.7.1
- Filet aux couleurs nationales invisible depuis la phase 2 (bandes sans hauteur) : désormais affiché.
- Légende des statuts de la page « À propos » qui débordait avec un grand texte.
- CI Android : nouvel essai aussi quand le NDK arrive tronqué (« Error reading Zip content »).
- Résultat : 156 tests réussis, compilations Android (4 APK), Web, Windows et iOS réussies (CI Flutter n° 22, `0bfca98`) ; Backend n° 5 réussi.

### Ajouté — Phase 3 : notes circulaires datées et calculateur des droits et taxes, client 0.7.0 (21 décembre 2026)
- Transcriptions vérifiées : note circulaire N°000001/MB/DGD/SC du 3 janvier 2024 (annexe 1 : 43 lignes de 20 % à 35 % ; annexe 2 : 23 lignes de viandes de 35 % à 20 % ; annexe 3 : TAI, 11 lignes ; annexe 4 : TCP, 74 lignes) et note N°000016/MB/DGD/SC du 22 avril 2024 (redevance informatique : 100 000 GNF par déclaration à partir du 1er mai 2024).
- Arrêté A/2020/517 lu par `scripts/import/parse_arrete_517.py` : 17 sigles, 81 régimes douaniers, 125 codes additionnels, 475 régimes fiscaux (droits dus par régime et code additionnel).
- Référentiel fiscal daté (migration 0004) : 16 règles avec source, page, période, priorité, interprétation et statut « À vérifier » ; commande `import-fiscal` (incluse dans `import-all`).
- Moteur de calcul (décisions D-020 et D-021), en Python et en Dart : règles choisies à la date de la déclaration, arithmétique décimale exacte, arrondi au franc inférieur par article (art. 154), TVA sur la valeur en douane augmentée des droits (arrêté d'application du TEC, art. 12), taxe sans assiette connue non calculée et résultat « incomplet », règle expirée, règles contradictoires, articles bloqués sur donnée invalide ; résultat toujours marqué « estimation ».
- 14 cas de calcul (`data/fixtures/calculs/cas_reference.json`), résultats attendus calculés indépendamment à partir des textes, communs au serveur et au client ; ils seront remplacés ou complétés par des bulletins de liquidation réels validés.
- API : `GET /fiscalite/regles`, `/fiscalite/regles/{code}`, `/fiscalite/regimes`, `/fiscalite/codes-additionnels`, `/fiscalite/regimes-fiscaux`, `/tarif/codes/{code}/regles`, `POST /calculations`, `GET /calculations/{id}`, `POST /calculations/{id}/recalcul`.
- Paquet de données `douane-guinee-pro-donnees-2026.12.3` (schéma 4) : référentiel fiscal hors connexion.
- Application : écran Calculateur (date de la déclaration, devises et taux de change, articles, régime et code additionnel ; résultat avec la source et le statut de chaque montant ; réserves ; export CSV ; copie), carte sur l'accueil, onglet « Simulations » dans Favoris (base personnelle au schéma 3), rubrique « Taux selon les textes datés » et bouton « Estimer les droits et taxes » sur la fiche marchandise.
- Client 0.7.0 : 148 tests réussis, compilations Android (4 APK), Web, Windows et iOS réussies (CI Flutter n° 16, `4091101`).

### Corrigé — Phase 3 (21 décembre 2026)
- Classe drift `Simulation` renommée `SimulationEnregistree` (conflit avec la classe `Simulation` de Flutter).
- Pastille de statut qui débordait des lignes du résultat sur un écran étroit.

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
