#!/usr/bin/env bash
# StudentLab · Area docente per sezioni (Da fare, Le mie materie, Materiale e comunicazioni)
#
# Lanciare dalla cartella del progetto, quella che contiene fe/ e BE/:
#   bash studentlab_update_docente/install_studentlab.sh --prova   mostra cosa cambierebbe, non tocca nulla
#   bash studentlab_update_docente/install_studentlab.sh           applica
# Per annullare: bash studentlab_update_docente/annulla_docente.sh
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
for f in fe/lib/social/teacher/teacher_materials_page.dart fe/lib/social/teacher/teacher_material_requests_page.dart \
         fe/lib/social/widgets/teacher_assignment_page.dart fe/lib/quiz/teacher/teacher_subject_tools_page.dart \
         fe/lib/dictionary/dictionary_moderation_page.dart fe/lib/social/news/public_news_editor_page.dart; do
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

echo "StudentLab · Area docente $( (( PROVA )) && echo '(PROVA: nessuna modifica)')"

OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT
# Prima si controlla che tutti i punti ci siano: se manca qualcosa non si tocca niente.
if ! python3 "$HERE/patch_docente.py" "$ROOT/fe" "$OUT" >/dev/null; then
  die "non riesco a preparare le modifiche: non cambio niente."
fi

echo "1. Pagina dell'Area docente"
put "$HERE/files/fe/lib/social/teacher/teacher_area_page.dart" "$ROOT/fe/lib/social/teacher/teacher_area_page.dart" \
    "nuove sezioni: Da fare, Le mie materie, Materiale e comunicazioni, In arrivo"

echo "2. Import al nome corretto"
while IFS= read -r -d '' f; do
  r="${f#"$OUT/"}"
  put "$f" "$ROOT/fe/$r" "importa teacher_area_page.dart"
done < <(find "$OUT" -type f -print0 | sort -z)

echo "3. File con il nome sbagliato"
OLDF="$ROOT/fe/lib/social/teacher/teachear_area_page.dart"
if [[ -f "$OLDF" ]]; then
  CHANGES=$((CHANGES + 1))
  if (( PROVA )); then
    info "toglierei $(rel "$OLDF"): sostituito da teacher_area_page.dart"
  else
    backup "$OLDF"
    rm -f -- "$OLDF"
    info "tolto $(rel "$OLDF") (copia in backup/)"
  fi
fi

echo
if (( PROVA )); then
  echo "Prova finita: $CHANGES modifiche da fare. Per applicarle rilancia senza --prova."
else
  echo "Fatto: $CHANGES modifiche."
  echo "Ora: (cd fe && flutter analyze lib/social lib/layers 2>&1 | grep -E 'error •|warning •' || echo 'Nessun errore o avviso')"
fi
