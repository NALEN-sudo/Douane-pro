# Client Flutter — DOUANE GUINÉE PRO

Application Android, iOS, Windows et Web, hors connexion. Application non officielle.

## Contenu (phase 2)

| Écran (§7.3) | Route | Données |
|---|---|---|
| Démarrage | — | ouverture du paquet hors connexion |
| Présentation | `/presentation` | premier lancement, puis Réglages |
| Tableau de bord | `/` | recherche, accès aux modules, reprise, favoris, version des données |
| Recherche globale | `/recherche?q=` | textes, tarif, dictionnaire, bibliothèque (FTS5, sans accents) |
| Bibliothèque juridique | `/textes` | Code, Statut, dictionnaire, 41 documents de référence |
| Sommaire d'un texte | `/textes/:code` | titres, chapitres, sections ; accès par numéro (« 356 bis ») |
| Consultation d'un article | `/textes/:code/articles/:numero` | texte, provenance, renvois, versions, note |
| Nomenclature tarifaire | `/tarif`, `/tarif/chapitres/:n` | sections, chapitres, positions et lignes |
| Fiche marchandise | `/tarif/codes/:code` | droits et taxes imprimés, statut, source |
| Dictionnaire | `/textes/dictionnaire` | 28 définitions de l'article 1er |
| Document et page | `/textes/bibliotheque/:code` | métadonnées, droits, pages (texte ou OCR) |
| Favoris, notes, historique | `/favoris` | base personnelle (drift), export des notes |
| Paramètres, à propos | `/reglages` | thème, taille du texte, sources, licences |

Les autres écrans du cahier des charges (connexion, calculateur, procédures, assistant, administration…)
viendront avec les phases du backend correspondantes : aucun bouton inactif n'est affiché.

## Architecture

- `lib/donnees/paquet.dart` : lecture seule du paquet SQLite + FTS5 produit par le backend
  (`python -m app.cli build-pack`), via `package:sqlite3`.
- `lib/donnees/utilisateur.dart` : base personnelle drift (favoris, notes, historique, réglages).
- `lib/donnees/ouverture_*.dart` : fichiers locaux (Android, iOS, Windows) ou WebAssembly et IndexedDB (Web).
- `lib/etat/fournisseurs.dart` : état Riverpod ; `lib/routes.dart` : GoRouter.
- `lib/theme/` : charte §7.1 (vert institutionnel, doré…), Source Sans 3 et Source Serif 4.
- Matériel : `package:material_ui` (Material séparé du framework depuis Flutter 3.47).

## Préparer et lancer

Flutter 3.50.3 (stable). Depuis ce dossier :

```bash
python -m pip install fonttools pillow
bash tool/preparer_donnees.sh            # copie et contrôle le paquet de données
python tool/preparer_polices.py          # polices réduites (sources figées, SHA-256 contrôlés)
flutter create --platforms=android,ios,windows,web --org com.douaneguineepro --project-name douane_guinee_pro .
python tool/configurer_plateformes.py    # nom, identifiant com.douaneguineepro.app, icônes
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # code drift
flutter test
flutter run
```

Pour le Web, télécharger aussi SQLite en WebAssembly : `bash tool/telecharger_sqlite_wasm.sh`.

Les dossiers de plate-forme, les polices réduites, le paquet copié et le code généré ne sont pas
versionnés : ils sont reproduits par les commandes ci-dessus, en local comme dans la CI.

## Intégration continue

`.github/workflows/flutter.yml` : analyse et tests (Ubuntu), APK Android, Web, Windows,
iOS non signé (macOS). Chaque étape est journalisée ; le journal de la dernière exécution est
publié sur la branche `ci-journal` (`RESUME.md` et un fichier par compilation). Les
compilations sont téléchargeables dans les artefacts de l'exécution.

### Quel APK installer sur Android ?

Chaque exécution produit trois APK à télécharger (artefacts de l'exécution) ; un quatrième, x86_64, sert aux émulateurs :

- `douane-guinee-pro-android-arm64-v8a` : la plupart des téléphones récents (le plus léger) ;
- `douane-guinee-pro-android-armeabi-v7a` : téléphones anciens, ou d'entrée de gamme dont Android est en 32 bits ;
- `douane-guinee-pro-android-universel` : fonctionne sur tous les téléphones, mais pèse plus lourd.

En cas de doute, installer l'APK universel ; si l'APK arm64-v8a refuse de s'installer, prendre armeabi-v7a.

### Mise à jour sur le téléphone

Depuis le 22 décembre 2026, les APK sont signés avec la clé permanente du projet (empreinte SHA-256 du certificat
`2C:81:EE:A4:9B:CE:B5:F3:23:45:7E:6E:FA:44:14:59:85:15:9A:43:F4:A7:7A:C5:49:82:8B:1B:2A:1B:0F:6E`) : une nouvelle version
s'installe par-dessus la précédente et garde les favoris, les notes, l'historique et les simulations. Les APK plus anciens
étaient signés avec la clé de test de la machine de construction : pour passer à un APK signé par la clé permanente, il faut
désinstaller une fois l'ancienne version (exporter les notes avant, depuis Favoris).

Depuis la version 0.9.0, l'application se met à jour elle-même (voir ci-dessous) ; la 0.9.0 doit être installée une fois à la main.

La clé et son mot de passe ne sont jamais dans le dépôt : la CI les lit dans les secrets `ANDROID_KEYSTORE_BASE64` et
`ANDROID_KEYSTORE_PASSWORD` (voir `SECURITY.md`). Sans ces secrets (copie du dépôt), les APK sont signés avec la clé de test.
Le journal Android de la CI donne l'empreinte de chaque APK et l'étape échoue si elle ne correspond pas à la clé.

### Mise à jour depuis l'application (version 0.9.0 et suivantes)

Chaque version poussée sur `main` dont les tests et la compilation Android réussissent est publiée par la CI dans les
[publications du dépôt](https://github.com/NALEN-sudo/Douane-pro/releases) : trois APK et `version.json` (version, notes,
taille et empreinte SHA-256 de chaque APK). Au lancement, l'application lit ce fichier ; si la version est plus récente,
un bandeau s'affiche sur le tableau de bord. « Mettre à jour » télécharge l'APK adapté au téléphone, contrôle sa taille et
son empreinte, puis ouvre l'installateur d'Android (toucher « Installer »). Réglages : « Rechercher une mise à jour ».

Pour publier une nouvelle version : augmenter `version` dans `pubspec.yaml` et `versionApplication` dans
`lib/outils/application.dart`, réécrire `nouveautes.txt` (notes affichées sur la publication), pousser sur `main`.
Une version déjà publiée (étiquette `v<version>` existante) n'est pas republiée.

## Auteur et droits

© 2026 NALEN KEITA. Tous droits réservés. Contact : +224 622 26 02 00.
La mention figure sur le tableau de bord (pied de page), l'écran de démarrage, les réglages, la page « À propos », la page des licences, les textes copiés, partagés ou exportés, les propriétés du programme Windows (`CompanyName`, `LegalCopyright`) et les métadonnées de la version Web (`author`, `copyright`). Identité guinéenne : drapeau (`DrapeauGuinee`, `lib/composants/marque.dart`) et filet aux couleurs nationales ; ni armoiries ni logo de l'administration, l'application n'étant pas officielle.
