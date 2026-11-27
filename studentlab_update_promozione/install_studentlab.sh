#!/usr/bin/env bash
# StudentLab · Promozione a docente (backend + app)
#
# Lanciare dalla cartella del progetto, quella che contiene fe/ e BE/:
#   bash studentlab_update_promozione/install_studentlab.sh --prova   mostra cosa cambierebbe, non tocca nulla
#   bash studentlab_update_promozione/install_studentlab.sh           applica
# Per annullare: bash studentlab_update_promozione/annulla_promozione.sh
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
for f in BE/models/teacher_assignment.py BE/models/subject.py BE/core/security.py BE/alembic/versions \
         fe/lib/social/widgets/teacher_assignment_page.dart fe/lib/social/widgets/edit_social_profile_page.dart \
         fe/lib/social/admin/admin_panel_page.dart fe/lib/services/user_facing_error.dart; do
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

echo "StudentLab · Promozione a docente $( (( PROVA )) && echo '(PROVA: nessuna modifica)')"

OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT
# Prima si controlla che tutti i punti ci siano: se manca qualcosa non si tocca niente.
if ! python3 "$HERE/patch_promozione.py" "$ROOT" "$OUT" >/dev/null; then
  die "non trovo i punti da modificare: non cambio niente. Mandami l'errore qui sopra."
fi

echo "1. Backend"
put "$HERE/files/BE/models/teacher_promotion_request.py" "$ROOT/BE/models/teacher_promotion_request.py" "tabella delle richieste"
put "$HERE/files/BE/schemas/teacher_promotion.py" "$ROOT/BE/schemas/teacher_promotion.py" "dati in ingresso e in uscita"
put "$HERE/files/BE/services/teacher_promotion.py" "$ROOT/BE/services/teacher_promotion.py" "regole: richiesta, annullo, approva/rifiuta"
put "$HERE/files/BE/routes/teacher_promotion.py" "$ROOT/BE/routes/teacher_promotion.py" "/me/teacher_promotion e /admin/teacher_promotions"

echo "2. App"
put "$HERE/files/fe/lib/services/teacher_promotion_api_service.dart" "$ROOT/fe/lib/services/teacher_promotion_api_service.dart" "chiamate al backend"
put "$HERE/files/fe/lib/social/teacher/teacher_promotion_page.dart" "$ROOT/fe/lib/social/teacher/teacher_promotion_page.dart" "pagina «Diventa docente»"
put "$HERE/files/fe/lib/social/admin/admin_teacher_promotions_page.dart" "$ROOT/fe/lib/social/admin/admin_teacher_promotions_page.dart" "Admin: «Promozioni a docente»"

echo "3. Modifiche"
declare -A WHAT=(
  [BE/main.py]="registra le rotte della promozione"
  [BE/alembic/versions/b941teacher_promotion.py]="migrazione: tabella teacher_promotion_requests"
  [fe/lib/social/widgets/teacher_assignment_page.dart]="selettore delle materie riusabile (selectOnly)"
  [fe/lib/social/widgets/edit_social_profile_page.dart]="«Diventa docente» sotto Disponibilità"
  [fe/lib/social/admin/admin_panel_page.dart]="riquadro «Promozioni a docente»"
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
