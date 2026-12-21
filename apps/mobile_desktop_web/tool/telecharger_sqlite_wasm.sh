#!/usr/bin/env bash
# Télécharge sqlite3.wasm (version Web de SQLite, avec FTS5) correspondant à la
# version du paquet Dart sqlite3 retenue dans pubspec.lock. Nécessaire pour la
# compilation Web uniquement. Lancer après `flutter pub get`.
set -euo pipefail

APP="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="$(awk '/^  sqlite3:$/ {f=1} f && /^    version:/ {gsub(/"/, "", $2); print $2; exit}' "$APP/pubspec.lock")"
if [ -z "$VERSION" ]; then
  echo "Version de sqlite3 introuvable dans pubspec.lock" >&2
  exit 1
fi
URL="https://github.com/simolus3/sqlite3.dart/releases/download/sqlite3-$VERSION/sqlite3.wasm"
curl -fsSL --retry 3 -o "$APP/web/sqlite3.wasm" "$URL"
echo "sqlite3.wasm $VERSION téléchargé ($(wc -c < "$APP/web/sqlite3.wasm") octets)"
