#!/usr/bin/env bash
# StudentLab · Calendario · annulla l'installazione
# Lanciare dalla cartella del progetto (quella che contiene fe/ e BE/):
#   bash studentlab_update_calendario/annulla_calendario.sh
#
# Rimette i file com'erano e toglie i file nuovi (backend e app).
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(pwd)"
BACKUP="$HERE/backup"
CREATED="$HERE/creati.txt"

[[ -f "$ROOT/fe/pubspec.yaml" ]] || { echo "ERRORE: lancia lo script dalla cartella del progetto." >&2; exit 1; }

if [[ -f "$CREATED" ]]; then
  while IFS= read -r r; do
    r="${r%$'\r'}"
    [[ -n "$r" && "$r" != /* && "$r" != *..* ]] || { echo "  salto voce non valida: $r"; continue; }
    if [[ -e "$ROOT/$r" ]]; then rm -rf -- "${ROOT:?}/$r"; echo "  rimosso $r"; fi
  done < "$CREATED"
  rm -f "$CREATED"
fi

if [[ -d "$BACKUP" ]]; then
  while IFS= read -r -d '' f; do
    r="${f#"$BACKUP/"}"
    mkdir -p "$ROOT/$(dirname "$r")"
    cp -p "$f" "$ROOT/$r"
    echo "  ripristinato $r"
  done < <(find "$BACKUP" -type f -print0)
  rm -rf -- "$BACKUP"
fi


echo "Calendario annullato: torna la pagina di prima."
