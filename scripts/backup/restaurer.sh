#!/usr/bin/env bash
# Restauration d'une sauvegarde chiffrée dans une base CIBLE (qui doit exister et être vide ou remplaçable).
#   TARGET_URL=postgresql://user:mdp@hote:5432/dgp_restauree PASSPHRASE_FILE=... ./restaurer.sh FICHIER.dump.enc
# Vérifie l'empreinte avant de déchiffrer. Ne touche jamais à une autre base que TARGET_URL.
set -euo pipefail
file="${1:?usage : restaurer.sh FICHIER.dump.enc}"
: "${TARGET_URL:?TARGET_URL manquant}"
: "${PASSPHRASE_FILE:?PASSPHRASE_FILE manquant}"
PG_RESTORE="${PG_RESTORE:-pg_restore}"
( cd "$(dirname "$file")" && sha256sum --check --quiet "$(basename "$file").sha256" ) \
  || { echo "Empreinte invalide : restauration annulée" >&2; exit 3; }
openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 -pass "file:$PASSPHRASE_FILE" -in "$file" \
  | "$PG_RESTORE" --clean --if-exists --no-owner --no-privileges --exit-on-error --dbname "$TARGET_URL"
echo "Restauration terminée dans la base cible"
