"""Prépare les polices de l'application (Source Sans 3 et Source Serif 4, licence OFL).

Les fichiers d'origine sont téléchargés depuis les versions publiées par Adobe
sur GitHub (étiquettes figées), contrôlés par leur empreinte SHA-256, puis
réduits aux caractères latins utiles au français (fontTools). Les polices
produites ne sont pas versionnées : lancer ce script avant de compiler.

    python -m pip install fonttools
    python tool/preparer_polices.py
"""
import hashlib
import pathlib
import sys
import urllib.request

from fontTools import subset

APP = pathlib.Path(__file__).resolve().parent.parent
SORTIE = APP / "assets" / "polices"
BASE = "https://raw.githubusercontent.com/adobe-fonts"
POLICES = {
    "SourceSans3-Regular.ttf": ("source-sans/3.052R", "4644c81b86ec9caaa76b634889968ed3c4f4f52f054855933acc7c2b21e53b0f"),
    "SourceSans3-Medium.ttf": ("source-sans/3.052R", "a7af35c1cab5dd0b29d742f86f2edfdf83fa7ec213643e765c5c51a2dc24edbc"),
    "SourceSans3-Semibold.ttf": ("source-sans/3.052R", "a3f4f8dcf343a8f24dc61951de93f3ba1558b15cd250ba24af8a40e957081b7d"),
    "SourceSans3-Bold.ttf": ("source-sans/3.052R", "9214b9d95e4231c609802815c2646c98174e2102d0d37f88978a7f8e71006e6a"),
    "SourceSerif4-Regular.ttf": ("source-serif/4.005R", "e5a4ee6a3d87bb9024796be390c6771e2a0eb1883dae25effaf57ca01668e24b"),
    "SourceSerif4-It.ttf": ("source-serif/4.005R", "9d2950a8f1da66e21502c35d646a1d2148e79f9ea43fd2158cf02f5232e7f430"),
    "SourceSerif4-Semibold.ttf": ("source-serif/4.005R", "36db62940cb5728b12b1802476dc7fcf4c6c519a7bdd476ba23a4e555fc4655f"),
}
CARACTERES = (
    "U+0020-007E,U+00A0-00FF,U+0152-0153,U+0178,U+02BC,U+02C6,U+02DC,U+03BC,U+2009-200B,"
    "U+2010-2027,U+202F,U+2030-203A,U+2044,U+20AC,U+2116,U+2122,U+2190-2193,U+2212,U+2264-2265,U+2070-2079"
)
FONCTIONS = "kern,liga,clig,calt,ccmp,locl,mark,mkmk,tnum,lnum,onum,pnum,frac,sups,ordn"


def main() -> int:
    cache = APP / ".dart_tool" / "polices-sources"
    cache.mkdir(parents=True, exist_ok=True)
    SORTIE.mkdir(parents=True, exist_ok=True)
    for nom, (depot, empreinte) in POLICES.items():
        source = cache / nom
        if not source.exists() or hashlib.sha256(source.read_bytes()).hexdigest() != empreinte:
            with urllib.request.urlopen(f"{BASE}/{depot}/TTF/{nom}", timeout=60) as reponse:
                source.write_bytes(reponse.read())
        obtenue = hashlib.sha256(source.read_bytes()).hexdigest()
        if obtenue != empreinte:
            print(f"Empreinte inattendue pour {nom} : {obtenue}", file=sys.stderr)
            return 1
        subset.main([
            str(source),
            f"--unicodes={CARACTERES}",
            f"--layout-features={FONCTIONS}",
            f"--output-file={SORTIE / nom}",
        ])
        print(f"{nom} : {(SORTIE / nom).stat().st_size} octets")
    return 0


if __name__ == "__main__":
    sys.exit(main())
