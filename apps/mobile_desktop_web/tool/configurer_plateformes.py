"""Configure les dossiers de plate-forme produits par `flutter create`.

Les dossiers android/, ios/, windows/ et web/ ne sont pas versionnés : ils sont
générés par `flutter create` (modèles de la version de Flutter utilisée), puis
ce script y applique l'identité de l'application :

- nom affiché « Douane Guinée Pro » et identifiant com.douaneguineepro.app
  (décision D-010) ;
- icônes dessinées ici (monogramme sur vert institutionnel, filet doré), aux
  tailles demandées par chaque plate-forme ;
- couleurs de lancement, métadonnées Web, ouverture des liens https, accès à
  Internet (inscription, mises à jour) et installation des mises à jour (Android) ;
- signature Android par la clé permanente quand la CI fournit ANDROID_KEYSTORE_PATH
  et ANDROID_KEYSTORE_PASSWORD (secrets GitHub) : les versions successives
  s'installent alors l'une par-dessus l'autre. Sans ces variables, la clé de test
  de la machine reste utilisée. Aucun mot de passe n'est écrit dans le code.

Utilisation (après `flutter create` et tool/preparer_polices.py) :

    python -m pip install pillow
    python tool/configurer_plateformes.py android ios windows web
"""
import json
import os
import pathlib
import re
import sys

from PIL import Image, ImageDraw, ImageFont

APP = pathlib.Path(__file__).resolve().parent.parent
NOM = "Douane Guinée Pro"
IDENTIFIANT = "com.douaneguineepro.app"
DESCRIPTION = "Textes douaniers, tarif et références de la Guinée, hors connexion. Application non officielle."
VERT = (0x10, 0x3D, 0x32)
DORE = (0xD4, 0xAF, 0x37)
BLANC = (0xFF, 0xFF, 0xFF)
DRAPEAU = [(0xCE, 0x11, 0x26), (0xFC, 0xD1, 0x16), (0x00, 0x94, 0x60)]
POLICE = APP / "assets" / "polices" / "SourceSerif4-Semibold.ttf"
AUTEUR = "NALEN KEITA"
DROITS = "© 2026 NALEN KEITA. Tous droits réservés."


class Echec(Exception):
    pass


def remplacer(chemin: pathlib.Path, motif: str, remplacement: str, *, compte: int = 0, drapeaux: int = 0) -> None:
    texte = chemin.read_text(encoding="utf-8")
    nouveau, n = re.subn(motif, remplacement, texte, count=compte, flags=drapeaux)
    if n == 0:
        raise Echec(f"{chemin.relative_to(APP)} : motif introuvable : {motif}")
    chemin.write_text(nouveau, encoding="utf-8")


# ---------------------------------------------------------------------------
# Icône

def icone(taille: int, *, plein_cadre: bool = True, zone_sure: float = 1.0) -> Image.Image:
    """Monogramme « DGP » en blanc sur vert, filet doré, bande aux couleurs du drapeau guinéen en pied.

    zone_sure < 1 réduit le motif (icônes « maskable » du Web)."""
    echelle = 1024
    img = Image.new("RGB", (echelle, echelle), VERT)
    dessin = ImageDraw.Draw(img)
    motif = echelle * zone_sure
    decalage = (echelle - motif) / 2
    police = ImageFont.truetype(str(POLICE), int(motif * 0.34))
    texte = "DGP"
    boite = dessin.textbbox((0, 0), texte, font=police)
    largeur, hauteur = boite[2] - boite[0], boite[3] - boite[1]
    x = (echelle - largeur) / 2 - boite[0]
    y = decalage + motif * 0.43 - hauteur / 2 - boite[1]
    dessin.text((x, y), texte, font=police, fill=BLANC)
    filet_y = decalage + motif * 0.64
    demi = motif * 0.20
    dessin.rectangle([echelle / 2 - demi, filet_y, echelle / 2 + demi, filet_y + motif * 0.018], fill=DORE)
    if plein_cadre:
        bande = echelle * 0.09
        for i, couleur in enumerate(DRAPEAU):
            dessin.rectangle(
                [i * echelle / 3, echelle - bande, (i + 1) * echelle / 3, echelle], fill=couleur
            )
    return img.resize((taille, taille), Image.Resampling.LANCZOS)


def enregistrer(img: Image.Image, chemin: pathlib.Path) -> None:
    chemin.parent.mkdir(parents=True, exist_ok=True)
    img.save(chemin, format="PNG")


# ---------------------------------------------------------------------------
# Plates-formes

def android() -> None:
    racine = APP / "android" / "app"
    manifeste = racine / "src" / "main" / "AndroidManifest.xml"
    remplacer(manifeste, r'android:label="[^"]*"', f'android:label="{NOM}"', compte=1)
    # Internet : inscription facultative et recherche des mises à jour ;
    # installation de paquets : ouverture de l'installateur sur l'APK téléchargé
    for permission in ["android.permission.INTERNET", "android.permission.REQUEST_INSTALL_PACKAGES"]:
        if permission not in manifeste.read_text(encoding="utf-8"):
            remplacer(
                manifeste,
                r"(\n\s*)<application",
                rf'\1<uses-permission android:name="{permission}" />\1<application',
                compte=1,
            )
    if "android.intent.action.VIEW" not in manifeste.read_text(encoding="utf-8"):
        remplacer(
            manifeste,
            r"<queries>",
            "<queries>\n        <!-- Ouverture des sources publiées dans le navigateur (url_launcher). -->\n"
            "        <intent>\n            <action android:name=\"android.intent.action.VIEW\" />\n"
            "            <data android:scheme=\"https\" />\n        </intent>",
            compte=1,
        )
    gradle = racine / "build.gradle.kts"
    remplacer(gradle, r'applicationId = "[^"]*"', f'applicationId = "{IDENTIFIANT}"', compte=1)
    signature_android(gradle)
    for fond in ["drawable", "drawable-v21"]:
        fichier = racine / "src" / "main" / "res" / fond / "launch_background.xml"
        if fichier.exists():
            remplacer(
                fichier,
                r'<item android:drawable="[^"]*" />',
                '<item><color android:color="#FF103D32" /></item>',
                compte=1,
            )
    for dossier, taille in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
        enregistrer(icone(taille), racine / "src" / "main" / "res" / f"mipmap-{dossier}" / "ic_launcher.png")


ALIAS_CLE = "douaneguineepro"
BLOC_SIGNATURE = f"""
    signingConfigs {{
        create("release") {{
            // Clé permanente fournie par la CI (secrets GitHub) : rien de secret dans le code.
            storeFile = file(System.getenv("ANDROID_KEYSTORE_PATH")!!)
            storePassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
            keyAlias = "{ALIAS_CLE}"
            keyPassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
        }}
    }}
"""


def signature_android(gradle: pathlib.Path) -> None:
    """Signe la version de publication avec la clé permanente si la CI la fournit."""
    if not os.environ.get("ANDROID_KEYSTORE_PATH"):
        print("Signature Android : clé de test de la machine (ANDROID_KEYSTORE_PATH absent)")
        return
    if 'create("release")' not in gradle.read_text(encoding="utf-8"):
        remplacer(gradle, r"\n(\s*)buildTypes \{", lambda m: BLOC_SIGNATURE + "\n" + m.group(1) + "buildTypes {", compte=1)
    remplacer(
        gradle,
        r'signingConfig = signingConfigs\.getByName\("debug"\)',
        'signingConfig = signingConfigs.getByName("release")',
        compte=1,
    )
    print("Signature Android : clé permanente")


def ios() -> None:
    runner = APP / "ios" / "Runner"
    plist = runner / "Info.plist"
    remplacer(
        plist,
        r"(<key>CFBundleDisplayName</key>\s*<string>)[^<]*(</string>)",
        rf"\g<1>{NOM}\g<2>",
        compte=1,
    )
    projet = APP / "ios" / "Runner.xcodeproj" / "project.pbxproj"
    remplacer(projet, r"PRODUCT_BUNDLE_IDENTIFIER = [^;.]+(?:\.[^;.]+)*?(\.RunnerTests)?;",
              lambda m: f"PRODUCT_BUNDLE_IDENTIFIER = {IDENTIFIANT}{m.group(1) or ''};")
    jeu = runner / "Assets.xcassets" / "AppIcon.appiconset"
    contenu = json.loads((jeu / "Contents.json").read_text(encoding="utf-8"))
    for image in contenu["images"]:
        nom = image.get("filename")
        if not nom:
            continue
        cote = float(image["size"].split("x")[0])
        facteur = float(image.get("scale", "1x").rstrip("x"))
        enregistrer(icone(round(cote * facteur)), jeu / nom)


def windows() -> None:
    runner = APP / "windows" / "runner"
    remplacer(
        runner / "main.cpp",
        r'window\.Create\(L"[^"]*"',
        lambda m: 'window.Create(L"Douane Guin\\u00e9e Pro"',
        compte=1,
    )
    rc = runner / "Runner.rc"
    for cle in ["FileDescription", "ProductName"]:
        remplacer(rc, rf'VALUE "{cle}", "[^"]*"', f'VALUE "{cle}", "{NOM}"', compte=1)
    remplacer(rc, r'VALUE "CompanyName", "[^"]*"', f'VALUE "CompanyName", "{AUTEUR}"', compte=1)
    remplacer(rc, r'VALUE "LegalCopyright", "[^"]*"', f'VALUE "LegalCopyright", "{DROITS}"', compte=1)
    # Nom du programme : DouaneGuineePro.exe plutôt que douane_guinee_pro.exe.
    remplacer(APP / "windows" / "CMakeLists.txt", r'set\(BINARY_NAME "[^"]*"\)', 'set(BINARY_NAME "DouaneGuineePro")', compte=1)
    remplacer(rc, r'VALUE "InternalName", "[^"]*"', 'VALUE "InternalName", "DouaneGuineePro"', compte=1)
    remplacer(rc, r'VALUE "OriginalFilename", "[^"]*"', 'VALUE "OriginalFilename", "DouaneGuineePro.exe"', compte=1)
    tailles = [16, 24, 32, 48, 64, 128, 256]
    image = icone(256)
    image.save(runner / "resources" / "app_icon.ico", format="ICO", sizes=[(t, t) for t in tailles])


def web() -> None:
    racine = APP / "web"
    index = racine / "index.html"
    remplacer(index, r"<title>[^<]*</title>", f"<title>{NOM}</title>", compte=1)
    remplacer(index, r'<meta name="description" content="[^"]*">', f'<meta name="description" content="{DESCRIPTION}">', compte=1)
    remplacer(index, r'(<meta name="apple-mobile-web-app-title" content=")[^"]*(">)', rf"\g<1>{NOM}\g<2>", compte=1)
    if 'name="theme-color"' not in index.read_text(encoding="utf-8"):
        remplacer(index, r'<meta charset="UTF-8">', '<meta charset="UTF-8">\n  <meta name="theme-color" content="#103D32">', compte=1)
    remplacer(index, r'<html>', '<html lang="fr">', compte=1)
    remplacer(
        index,
        r'(<meta name="description" content="[^"]*">)',
        rf'\g<1>\n  <meta name="author" content="{AUTEUR}">\n  <meta name="copyright" content="{DROITS}">',
        compte=1,
    )
    manifeste = racine / "manifest.json"
    donnees = json.loads(manifeste.read_text(encoding="utf-8"))
    donnees.update({
        "name": NOM,
        "short_name": "Douane Pro",
        "description": DESCRIPTION,
        "background_color": "#103D32",
        "theme_color": "#103D32",
        "orientation": "any",
        "lang": "fr",
    })
    manifeste.write_text(json.dumps(donnees, ensure_ascii=False, indent=4) + "\n", encoding="utf-8")
    enregistrer(icone(192), racine / "icons" / "Icon-192.png")
    enregistrer(icone(512), racine / "icons" / "Icon-512.png")
    enregistrer(icone(192, plein_cadre=False, zone_sure=0.8), racine / "icons" / "Icon-maskable-192.png")
    enregistrer(icone(512, plein_cadre=False, zone_sure=0.8), racine / "icons" / "Icon-maskable-512.png")
    enregistrer(icone(32, plein_cadre=False), racine / "favicon.png")


PLATES_FORMES = {"android": android, "ios": ios, "windows": windows, "web": web}


def main(arguments: list[str]) -> int:
    if not POLICE.exists():
        print("Police absente : lancer d'abord tool/preparer_polices.py", file=sys.stderr)
        return 1
    demandees = arguments or list(PLATES_FORMES)
    for nom in demandees:
        if nom not in PLATES_FORMES:
            print(f"Plate-forme inconnue : {nom}", file=sys.stderr)
            return 1
        if not (APP / nom).is_dir():
            print(f"Dossier {nom}/ absent : lancer flutter create --platforms={nom} .", file=sys.stderr)
            return 1
        try:
            PLATES_FORMES[nom]()
        except Echec as e:
            print(f"Échec ({nom}) : {e}", file=sys.stderr)
            return 1
        print(f"{nom} : configuré")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
