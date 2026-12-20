# Douanes GN : Code des Douanes et Statut du personnel

Application de consultation hors ligne de deux textes de la République de Guinée :

- **Code des Douanes** (Loi L/2015/007/1 du 25 mai 2015) : 13 titres, 57 chapitres, 467 articles.
- **Statut particulier du personnel de l’Administration des Douanes** (Loi L/2019/0057/AN, adoptée le 30 décembre 2019) : 9 chapitres, 63 articles.

Fonctions : sommaire dépliable (titres, chapitres, sections, paragraphes), accès direct par numéro d’article, recherche plein texte sans tenir compte des accents, renvois cliquables entre articles (« article 48 » ouvre l’article 48), favoris, notes personnelles, historique, mode sombre, taille du texte réglable, balayage gauche/droite pour passer d’un article à l’autre. Tout fonctionne sans connexion.

Une seule base de code sert les quatre plateformes : le dossier `www/` contient l’application (un fichier `index.html` autonome).

---

## Contenu du dossier

| Dossier | Rôle |
|---|---|
| `www/` | L’application web (PWA). Copiée automatiquement dans les projets Android et iOS. |
| `android/` | Projet Android natif (Android Studio). |
| `ios/` | Projet iOS natif (Xcode, Swift Package Manager). |
| `windows/` | Sources de l’application Windows (Electron). |
| `assets/` | Icône et écran de démarrage d’origine (1024 px, 2732 px). |
| `outils/` | Scripts qui ont extrait les textes des PDF et construit l’application. |
| `.github/workflows/` | Construction automatique de l’APK Android sur GitHub. |

L’identifiant de l’application est `gn.douanes.textes`. Changez-le dans `capacitor.config.json` (puis `npx cap sync`) avant toute publication sur un store si vous préférez un autre identifiant, par exemple celui de votre organisation.

---

## Android

### Option 1 : sans rien installer (GitHub)

1. Créez un dépôt sur github.com et envoyez-y ce dossier (bouton « Add file » puis « Upload files », ou `git push`).
2. Ouvrez l’onglet **Actions** du dépôt : la construction « APK Android » démarre seule (environ 5 minutes).
3. Ouvrez l’exécution terminée et téléchargez **Douanes-GN-Android-APK** dans la section « Artifacts ».
4. Copiez l’APK sur le téléphone et ouvrez-le (autorisez « Installer des applications inconnues » si Android le demande).

### Option 2 : Android Studio

Prérequis : Node.js 20 ou plus récent, Android Studio (avec JDK 21).

```bash
npm install
npx cap sync android
npx cap open android
```

Dans Android Studio : menu **Build > Build App Bundle(s) / APK(s) > Build APK(s)**.
Pour le Google Play Store : **Build > Generate Signed App Bundle / APK** (fichier `.aab` signé avec votre clé).

---

## iPhone et iPad (iOS)

Prérequis : un Mac avec Xcode 16 ou plus récent, et Node.js 20+.

```bash
npm install
npx cap sync ios
npx cap open ios
```

Dans Xcode : choisissez votre équipe (onglet *Signing & Capabilities*), branchez l’iPhone et cliquez sur ▶.
Pour l’App Store : **Product > Archive**, puis *Distribute App* (compte Apple Developer requis).

Sans Mac : publiez le dossier `www/` sur un hébergement HTTPS (voir « Version web » ci-dessous), ouvrez l’adresse dans Safari, puis **Partager > Sur l’écran d’accueil**. L’application s’installe avec son icône et fonctionne hors ligne.

---

## Windows

L’application prête à l’emploi est livrée à part : **Douanes-GN-Windows.zip**.
Décompressez-le (clic droit > *Extraire tout*), puis lancez `Douanes GN.exe` dans le dossier obtenu. Vous pouvez épingler l’application à la barre des tâches.
Au premier lancement, Windows SmartScreen peut afficher un avertissement car l’exécutable n’est pas signé : *Informations complémentaires > Exécuter quand même*.

Pour la reconstruire (sur un PC Windows, Node.js 20+) :

```bash
cd windows
xcopy /E /I ..\www www
npm install
npm run dist
```

Le résultat est un installeur `Douanes-GN-Installation-1.0.0.exe` (dossier `windows/out/`), qui crée les raccourcis sur le bureau et dans le menu Démarrer.

---

## Version web installable (Android, iOS, Windows, Mac)

Le dossier `www/` peut être déposé tel quel sur n’importe quel hébergement HTTPS : GitHub Pages, Netlify (glisser-déposer du dossier sur app.netlify.com/drop), ou le serveur de la Direction générale des Douanes.
Depuis l’adresse obtenue :
- **Android (Chrome)** : menu ⋮ > *Installer l’application* ;
- **iPhone (Safari)** : *Partager > Sur l’écran d’accueil* ;
- **Windows (Edge ou Chrome)** : icône d’installation dans la barre d’adresse.

Une fois installée, l’application fonctionne sans connexion.

---

## Mettre à jour les textes

Les textes sont dans `outils/data/code.json` et `outils/data/statut.json`.

- `outils/parse_code.py` extrait le Code des Douanes du PDF (titres, chapitres, sections, articles, gras) : `python3 parse_code.py CODE-DES-DOUANES.pdf data/code.json` (nécessite `pip install pymupdf`).
- `outils/statut_data.py` contient le Statut, transcrit à partir de l’exemplaire scanné.
- `outils/template.html` est le code de l’application ; `outils/build.py` assemble `www/`.

Après modification, dans le dossier `outils/` : `npm install` (polices), puis `python3 build.py` (nécessite aussi `rsvg-convert` pour les icônes). Copiez ensuite `outils/dist/www` à la place de `www/`, puis lancez `npx cap sync`.

---

## Remarques sur les textes

- Le Code des Douanes a été extrait du PDF numérique ; une vérification mot à mot confirme que les 45 548 mots du texte sont identiques au PDF.
- Le Statut provient d’un document scanné : il a été transcrit par reconnaissance de caractères puis relu page par page. Une relecture humaine contre l’original reste recommandée.
- Les coquilles du document source ont été conservées (par exemple « MARCHANDISSES », ou le renvoi à l’article 37 dans l’article 41 du Statut).
- Seule la version publiée au Journal Officiel de la République de Guinée fait foi.
