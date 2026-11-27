#!/usr/bin/env bash
# StudentLab · Fonti degli avvisi come dati (backend + script orario + app)
#
# Lanciare dalla cartella del progetto, quella che contiene fe/ e BE/:
#   bash studentlab_update_fonti/install_studentlab.sh --prova   mostra cosa cambierebbe, non tocca nulla
#   bash studentlab_update_fonti/install_studentlab.sh           applica
# Per annullare: bash studentlab_update_fonti/annulla_fonti.sh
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
for f in BE/routes/dmi_external_notice.py BE/services/dmi_notice_scraper.py BE/scripts/sync_dmi_notices.py \
         BE/alembic/versions fe/lib/services/public_news_api_service.dart fe/lib/social/news/institutional_news_page.dart \
         fe/lib/social/admin/admin_hub_page.dart; do
  [[ -e "$ROOT/$f" ]] || die "manca $f. Servono l'Admin Panel per argomento (studentlab_update_admin) e il progetto completo."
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

echo "StudentLab · Fonti degli avvisi $( (( PROVA )) && echo '(PROVA: nessuna modifica)')"

OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT
# Prima si controlla che tutti i punti ci siano: se manca qualcosa non si tocca niente.
if ! python3 "$HERE/patch_fonti.py" "$ROOT" "$OUT" >/dev/null; then
  die "non trovo i punti da modificare: non cambio niente. Mandami l'errore qui sopra."
fi

echo "1. Backend"
put "$HERE/files/BE/models/notice_source.py" "$ROOT/BE/models/notice_source.py" "tabella delle fonti"
put "$HERE/files/BE/schemas/notice_source.py" "$ROOT/BE/schemas/notice_source.py" "dati in ingresso e in uscita"
put "$HERE/files/BE/services/notice_sources.py" "$ROOT/BE/services/notice_sources.py" "lettura e gestione delle fonti"
put "$HERE/files/BE/routes/notice_sources.py" "$ROOT/BE/routes/notice_sources.py" "/admin/notice-sources"

echo "2. App"
put "$HERE/files/fe/lib/services/notice_sources_api_service.dart" "$ROOT/fe/lib/services/notice_sources_api_service.dart" "chiamate al backend"
put "$HERE/files/fe/lib/social/admin/admin_notice_sources_page.dart" "$ROOT/fe/lib/social/admin/admin_notice_sources_page.dart" "Admin: «Fonti degli avvisi»"

echo "3. Modifiche"
declare -A WHAT=(
  [BE/main.py]="registra le rotte delle fonti"
  [BE/alembic/versions/b942notice_sources.py]="migrazione: tabella notice_sources con le 11 fonti di oggi"
  [BE/routes/dmi_external_notice.py]="le fonti si leggono dal database (con quelle di prima se manca)"
  [BE/services/dmi_notice_scraper.py]="lo scraper accetta fonti nuove, non solo DMI e DSBGA"
  [BE/scripts/sync_dmi_notices.py]="lo script orario chiede le fonti all'API"
  [fe/lib/services/public_news_api_service.dart]="getNoticeSources"
  [fe/lib/social/news/institutional_news_page.dart]="filtri da dipartimenti e corsi delle fonti, non più scritti nel codice"
  [fe/lib/social/admin/admin_panel_page.dart]="«Fonti degli avvisi» attiva in Istituzione"
)
while IFS= read -r -d '' f; do
  r="${f#"$OUT/"}"
  put "$f" "$ROOT/$r" "${WHAT[$r]:-modificato}"
done < <(find "$OUT" -type f -print0 | sort -z)

echo
if (( PROVA )); then
  echo "Prova finita: $CHANGES modifiche da fare. Per applicarle rilancia senza --prova."
else
  echo "Fatto: $CHANGES modifiche."
  echo "Ora:"
  echo "  (cd BE && alembic upgrade head)          # database: crea la tabella"
  echo "  (cd fe && flutter analyze lib/social lib/services && flutter run -d linux)"
fi
