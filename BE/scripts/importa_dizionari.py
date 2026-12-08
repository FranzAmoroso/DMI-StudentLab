"""Importa nel Dizionario della Home tutti i dizionari JSON del repository, come BOZZE da approvare.

Legge BE/data/*/*/dictionary/*.json (i dizionari scritti a mano, per esempio Reti e Strutture discrete) e
BE/data/*/*/dictionary/argomenti/*.json (le voci per argomento create da scripts/crea_voci_argomenti.py).
Per ogni file trova la materia nel database (codice del corso e del dipartimento, poi il nome) e usa la
stessa importazione del pulsante «Importa» dell'admin (services/dictionary.import_dictionary): le voci
diventano bozze in Moderazione, collegate al file di domande da cui vengono. Le voci già pubblicate e uguali
si saltano, quelle rifiutate prima non tornano. Si può rilanciare senza fare doppioni.

Dalla cartella BE, con il .env del database:
  python scripts/importa_dizionari.py --email tua@email --prova   # mostra le materie trovate, non scrive
  python scripts/importa_dizionari.py --email tua@email           # crea le bozze
Poi nell'app: Dizionario → Moderazione → approva (anche tutte insieme).
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from sqlalchemy import func  # noqa: E402

from core.database import SessionLocal  # noqa: E402
from models.user import User  # noqa: E402
from services.dictionary import DATA_ROOT, SCHEMA, import_dictionary, is_admin, match_subject  # noqa: E402


def files() -> list[Path]:
    found = sorted(DATA_ROOT.glob('*/*/dictionary/*.json')) + sorted(DATA_ROOT.glob('*/*/dictionary/argomenti/*.json'))
    return [f for f in found if f.is_file()]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument('--email', required=True, help="email dell'admin che firma le bozze")
    parser.add_argument('--prova', action='store_true', help='mostra cosa farebbe, senza scrivere')
    args = parser.parse_args()

    db = SessionLocal()
    try:
        user = db.query(User).filter(func.lower(User.email) == args.email.strip().lower()).first()
        if user is None or not is_admin(user):
            print('ERRORE: serve l\'email di un amministratore esistente.')
            return 1
        totals = {'created': 0, 'updated': 0, 'unchanged': 0, 'already_published': 0, 'rejected_before': 0,
                  'skipped': 0}
        missing = []
        for path in files():
            rel = path.relative_to(DATA_ROOT)
            try:
                data = json.loads(path.read_text(encoding='utf-8'))
            except (OSError, json.JSONDecodeError) as exc:
                print(f'  salto {rel}: non leggibile ({exc})')
                continue
            if data.get('schema') not in (SCHEMA, None) or not isinstance(data.get('entries'), list):
                print(f'  salto {rel}: non è un dizionario StudentLab')
                continue
            subject, candidates = match_subject(db, data.get('metadata') or {})
            if subject is None:
                names = ', '.join(f'{c.name} ({c.course_code})' for c in candidates) or 'nessuna'
                missing.append(str(rel))
                print(f'  NON TROVATA la materia di {rel} — candidate: {names}')
                continue
            if args.prova:
                print(f'  {rel} → {subject.name} ({subject.course_code}): {len(data["entries"])} voci')
                continue
            report = import_dictionary(db, data, user, subject, None)
            for key in totals:
                totals[key] += int(report.get(key) or 0)
            print(f'  {rel} → {subject.name}: {report.get("created", 0)} nuove bozze, '
                  f'{report.get("updated", 0)} aggiornate, {report.get("already_published", 0)} già pubblicate')
        if not args.prova:
            print(f'\nBozze nuove: {totals["created"]}, aggiornate: {totals["updated"]}, '
                  f'già pubblicate: {totals["already_published"]}, rifiutate prima: {totals["rejected_before"]}.')
            print('Approvale in: Dizionario → Moderazione.')
        if missing:
            print(f'\nMaterie non trovate ({len(missing)}): mandami queste righe.')
        return 0
    finally:
        db.close()


if __name__ == '__main__':
    sys.exit(main())
