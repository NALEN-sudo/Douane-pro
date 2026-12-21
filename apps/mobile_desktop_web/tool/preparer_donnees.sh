#!/usr/bin/env bash
# Copie le paquet de données hors connexion le plus récent (data/exports/packs/)
# dans les ressources de l'application, puis contrôle son empreinte SHA-256.
# À lancer avant `flutter run`, `flutter test` ou `flutter build`.
set -euo pipefail

APP="$(cd "$(dirname "$0")/.." && pwd)"
RACINE="$(cd "$APP/../.." && pwd)"
PAQUETS="$RACINE/data/exports/packs"

PAQUET="$(ls "$PAQUETS"/douane-guinee-pro-donnees-*.sqlite | sort -V | tail -n 1)"
MANIFESTE="${PAQUET%.sqlite}.json"
if [ ! -f "$MANIFESTE" ]; then
  echo "Manifeste introuvable : $MANIFESTE" >&2
  exit 1
fi

mkdir -p "$APP/assets/donnees"
cp "$PAQUET" "$APP/assets/donnees/donnees.sqlite"
cp "$MANIFESTE" "$APP/assets/donnees/manifeste.json"

ATTENDU="$(sed -n 's/.*"sha256": *"\([0-9a-f]\{64\}\)".*/\1/p' "$MANIFESTE" | head -n 1)"
if command -v sha256sum >/dev/null 2>&1; then
  OBTENU="$(sha256sum "$APP/assets/donnees/donnees.sqlite" | cut -d' ' -f1)"
else
  OBTENU="$(shasum -a 256 "$APP/assets/donnees/donnees.sqlite" | cut -d' ' -f1)"
fi
if [ "$ATTENDU" != "$OBTENU" ]; then
  echo "Empreinte du paquet incorrecte : attendu $ATTENDU, obtenu $OBTENU" >&2
  exit 1
fi
echo "Paquet copié : $(basename "$PAQUET") (SHA-256 $OBTENU)"
