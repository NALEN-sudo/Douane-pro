#!/usr/bin/env bash
# Sauvegarde chiffrée de la base PostgreSQL.
#   DATABASE_URL=postgresql://user:mdp@hote:5432/dgp BACKUP_DIR=/var/backups/dgp \
#   PASSPHRASE_FILE=/etc/douane-guinee-pro/backup.pass RETENTION_DAYS=30 ./sauvegarder.sh
# Produit : dgp-AAAAMMJJ-HHMMSS.dump.enc (pg_dump format personnalisé, AES-256, clé dérivée PBKDF2)
#           et son empreinte .sha256. Supprime les sauvegardes plus anciennes que RETENTION_DAYS.
set -euo pipefail
: "${DATABASE_URL:?DATABASE_URL manquant}"
: "${BACKUP_DIR:?BACKUP_DIR manquant}"
: "${PASSPHRASE_FILE:?PASSPHRASE_FILE manquant}"
RETENTION_DAYS="${RETENTION_DAYS:-30}"
PG_DUMP="${PG_DUMP:-pg_dump}"
[ -r "$PASSPHRASE_FILE" ] || { echo "Phrase de passe illisible : $PASSPHRASE_FILE" >&2; exit 2; }
mkdir -p "$BACKUP_DIR"
umask 077
name="dgp-$(date -u +%Y%m%d-%H%M%S).dump.enc"
tmp="$BACKUP_DIR/.${name}.part"
"$PG_DUMP" --format=custom --no-owner --no-privileges "$DATABASE_URL" \
  | openssl enc -aes-256-cbc -pbkdf2 -iter 200000 -salt -pass "file:$PASSPHRASE_FILE" -out "$tmp"
mv "$tmp" "$BACKUP_DIR/$name"
( cd "$BACKUP_DIR" && sha256sum "$name" > "$name.sha256" )
find "$BACKUP_DIR" -maxdepth 1 -name 'dgp-*.dump.enc*' -mtime +"$RETENTION_DAYS" -delete
echo "$BACKUP_DIR/$name"
