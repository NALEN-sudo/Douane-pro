#!/usr/bin/env bash
# Exécute une étape de l'intégration continue en la journalisant.
#   bash tool/ci.sh <journal> "<titre de l'étape>" <commande> [arguments…]
# La sortie complète va dans journal/<journal>.log, le code de sortie dans
# journal/<journal>.statut ; le code de la commande est renvoyé tel quel.
set -uo pipefail

NOM="$1"
TITRE="$2"
shift 2

APP="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$APP/journal"
JOURNAL="$APP/journal/$NOM.log"

{
  echo
  echo "=== $TITRE"
  echo "\$ $*"
} >> "$JOURNAL"

debut=$(date +%s)
"$@" 2>&1 | tee -a "$JOURNAL"
code=${PIPESTATUS[0]}
duree=$(( $(date +%s) - debut ))

echo "=== code de sortie : $code (${duree} s)" >> "$JOURNAL"
echo "$TITRE : code $code, ${duree} s" >> "$APP/journal/$NOM.statut"
exit "$code"
