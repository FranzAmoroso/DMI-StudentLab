#!/usr/bin/env bash
# StudentLab · Admin Panel per argomento («Da fare» + Esercizi, Materiale, Istituzione, Account)
#
# Lanciare dalla cartella del progetto, quella che contiene fe/ e BE/:
#   bash studentlab_update_admin/install_studentlab.sh --prova   mostra cosa cambierebbe, non tocca nulla
#   bash studentlab_update_admin/install_studentlab.sh           applica
# Per annullare: bash studentlab_update_admin/annulla_admin.sh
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
for f in fe/lib/social/admin/admin_panel_page.dart fe/lib/services/teacher_promotion_api_service.dart \
         fe/lib/social/admin/admin_teacher_promotions_page.dart fe/lib/services/public_news_api_service.dart; do
  [[ -e "$ROOT/$f" ]] || die "manca $f. Installa prima la Promozione a docente (studentlab_update_promozione)."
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

echo "StudentLab · Admin Panel per argomento $( (( PROVA )) && echo '(PROVA: nessuna modifica)')"

OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT
# Prima si controlla che tutti i punti ci siano: se manca qualcosa non si tocca niente.
if ! python3 "$HERE/patch_admin.py" "$ROOT/fe" "$OUT" >/dev/null; then
  die "non trovo i punti da modificare: non cambio niente. Mandami l'errore qui sopra."
fi

echo "1. File nuovi"
put "$HERE/files/fe/lib/social/admin/admin_hub_page.dart" "$ROOT/fe/lib/social/admin/admin_hub_page.dart" "pagina di una sezione, con contatori e «In arrivo»"
put "$HERE/files/fe/lib/social/admin/admin_news_manage_page.dart" "$ROOT/fe/lib/social/admin/admin_news_manage_page.dart" "Gestisci news: elenco di lavoro, non il feed degli studenti"

echo "2. Modifiche"
if [[ -f "$OUT/lib/social/admin/admin_panel_page.dart" ]]; then
  put "$OUT/lib/social/admin/admin_panel_page.dart" "$ROOT/fe/lib/social/admin/admin_panel_page.dart" "«Da fare» in cima e sezioni per argomento"
fi

echo
if (( PROVA )); then
  echo "Prova finita: $CHANGES modifiche da fare. Per applicarle rilancia senza --prova."
else
  echo "Fatto: $CHANGES modifiche."
  echo "Ora: (cd fe && flutter analyze lib/social/admin && flutter run -d linux)"
fi
