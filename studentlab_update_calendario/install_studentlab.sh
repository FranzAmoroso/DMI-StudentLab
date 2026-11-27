#!/usr/bin/env bash
# StudentLab · Calendario: festività e periodi direttamente sui giorni
#
# Lanciare dalla cartella del progetto, quella che contiene fe/ e BE/:
#   bash studentlab_update_calendario/install_studentlab.sh --prova   mostra cosa cambierebbe, non tocca nulla
#   bash studentlab_update_calendario/install_studentlab.sh           applica
# Per annullare: bash studentlab_update_calendario/annulla_calendario.sh
set -euo pipefail

PROVA=0
[[ "${1:-}" == "--prova" ]] && PROVA=1

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(pwd)"
BACKUP="$HERE/backup"
CREATED="$HERE/creati.txt"
CHANGES=0

die()  { echo "ERRORE: $*" >&2; exit 1; }
info() { echo "  $*"; }
rel()  { echo "${1#"$ROOT"/}"; }

[[ -f "$ROOT/fe/pubspec.yaml" && -f "$ROOT/BE/main.py" ]] || die "lancia lo script dalla cartella del progetto (quella che contiene fe/ e BE/)."
grep -Eq '^name: fe'$'\r''?$' "$ROOT/fe/pubspec.yaml" || die "fe/pubspec.yaml non è quello di StudentLab (name: fe)."
command -v python3 >/dev/null 2>&1 || die "serve python3."
for f in fe/lib/calendar/calendar_home_page.dart fe/lib/calendar/academic_year_2026_27.dart fe/lib/calendar/calendar_widgets.dart; do
  [[ -e "$ROOT/$f" ]] || die "manca $f: il progetto non è quello atteso."
done

backup() {
  local f="$1" r; r="$(rel "$f")"
  [[ -f "$f" && ! -e "$BACKUP/$r" ]] || return 0
  mkdir -p "$BACKUP/$(dirname "$r")"
  cp -p "$f" "$BACKUP/$r"
}
mark_created() {
  local r; r="$(rel "$1")"
  touch "$CREATED"
  grep -qxF "$r" "$CREATED" || echo "$r" >> "$CREATED"
}
put() {  # put <sorgente> <destinazione> <descrizione>
  local src="$1" dst="$2" what="$3"
  if [[ -f "$dst" ]] && cmp -s "$src" "$dst"; then return 0; fi
  CHANGES=$((CHANGES + 1))
  if (( PROVA )); then info "$( [[ -f "$dst" ]] && echo modificherei || echo aggiungerei ) $(rel "$dst"): $what"; return 0; fi
  if [[ -f "$dst" ]]; then backup "$dst"; else mark_created "$dst"; fi
  mkdir -p "$(dirname "$dst")"
  cat "$src" > "$dst"
  info "$(rel "$dst"): $what"
}

echo "StudentLab · Calendario $( (( PROVA )) && echo '(PROVA: nessuna modifica)')"

OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT
# Prima si controlla che tutti i punti ci siano: se manca qualcosa non si tocca niente.
if ! python3 "$HERE/patch_calendario.py" "$ROOT/fe" "$OUT" >/dev/null; then
  die "non trovo i punti da modificare: non cambio niente. Mandami l'errore qui sopra."
fi

echo "1. File nuovo"
put "$HERE/files/fe/lib/calendar/calendar_overlays.dart" "$ROOT/fe/lib/calendar/calendar_overlays.dart" \
    "festività italiane (Pasqua calcolata, Sant'Agata) e periodi del calendario didattico"

echo "2. Modifiche"
if [[ -f "$OUT/lib/calendar/calendar_home_page.dart" ]]; then
  put "$OUT/lib/calendar/calendar_home_page.dart" "$ROOT/fe/lib/calendar/calendar_home_page.dart" \
      "si apre sul mese; festività, periodi ed eventi visibili sui giorni; via la tendina"
fi

echo
if (( PROVA )); then
  echo "Prova finita: $CHANGES modifiche da fare. Per applicarle rilancia senza --prova."
else
  echo "Fatto: $CHANGES modifiche."
  echo "Ora: (cd fe && flutter analyze lib/calendar 2>&1 | grep -E 'error •|warning •' || echo 'Nessun errore o avviso')"
fi
