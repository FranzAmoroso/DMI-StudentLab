#!/usr/bin/env python3
"""StudentLab · Calendario: festività e periodi direttamente sui giorni.

Uso: python3 patch_calendario.py <cartella fe> <cartella di uscita>
Scrive in <uscita> solo i file da cambiare; si ferma senza scrivere niente
se un punto atteso manca. Idempotente.
"""
import os
import re
import sys

FE, OUT = sys.argv[1], sys.argv[2]
HERE = os.path.dirname(os.path.abspath(__file__))
REL = 'lib/calendar/calendar_home_page.dart'


class PatchError(Exception):
    pass


def method_span(t, signature, what):
    i = t.find(signature)
    if i < 0 or t.count(signature) != 1:
        raise PatchError('non trovo (una sola volta): ' + what)
    start = t.rfind('\n', 0, i) + 1
    j = t.index('{', i + len(signature) - 1)
    depth = 0
    k = j
    while k < len(t):
        if t[k] == '{':
            depth += 1
        elif t[k] == '}':
            depth -= 1
            if depth == 0:
                end = t.index('\n', k) + 1
                return start, end
        k += 1
    raise PatchError('graffa non chiusa: ' + what)


def once(t, old, new, what):
    if t.count(old) != 1:
        raise PatchError('non trovo (una sola volta): ' + what)
    return t.replace(old, new, 1)


def main():
    path = os.path.join(FE, REL)
    with open(path, encoding='utf-8', newline='') as f:
        raw = f.read()
    crlf = '\r\n' in raw
    t = raw.replace('\r\n', '\n')
    if '_dayCell(' in t:
        return
    with open(os.path.join(HERE, 'new_methods.dart'), encoding='utf-8') as f:
        methods = f.read()
    t = once(t, "import 'calendar_editor_page.dart';",
             "import 'calendar_editor_page.dart';\nimport 'calendar_overlays.dart';", 'import calendar_editor_page')
    # 1. si apre sul mese
    t = once(t, "  String _view = 'next';", "  String _view = 'month';", "_view = 'next'")
    # 2. i periodi senza id non si aprono
    t = once(t, '''  Future<void> _open(Map<String, dynamic> e) async {
''', '''  Future<void> _open(Map<String, dynamic> e) async {
    if (e['id'] == null || e['synthetic'] == true) return;
''', '_open')
    # 3. giorno e mese: sostituiti
    s, e = method_span(t, '  Future<void> _openCalendarDay(DateTime day, List<Map<String, dynamic>> events) async {', '_openCalendarDay')
    t = t[:s] + t[e:]
    s, e = method_span(t, '  Widget _monthGrid() {', '_monthGrid')
    t = t[:s] + methods + t[e:]
    # 4. via la tendina del calendario didattico: ora è sui giorni
    t, n = re.subn(r"\n[ \t]*if \(_university == null \|\| \(_university \?\? ''\)\.toLowerCase\(\)\.contains\('catania'\) \|\|\s*"
                   r"\(_university \?\? ''\)\.toLowerCase\(\) == 'unict'\) \.\.\.\[\s*const AcademicYear2026Card\(\),\s*"
                   r"const SizedBox\(height: 12\),\s*\],", '', t, count=1)
    if n != 1:
        raise PatchError('non trovo il riquadro AcademicYear2026Card nella pagina')
    # 5. riquadro «periodo in corso»: se il server non ne ha, quello del calendario didattico
    t = once(t, '''    if (_periods.isEmpty) return const SizedBox.shrink();
    final p = context.palette;
    final e = _periods.first;''', '''    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final List<Map<String, dynamic>> current = _periods.isNotEmpty
        ? _periods
        : (_isUnict ? academicPeriodEvents() : const <Map<String, dynamic>>[]).where((e) {
            final s = calendarDate(e['starts_at']);
            final f = calendarDate(e['ends_at']);
            return s != null && f != null && !today.isBefore(s) && !today.isAfter(f);
          }).toList();
    if (current.isEmpty) return const SizedBox.shrink();
    final p = context.palette;
    final e = current.first;''', '_periodBanner')
    if 'academic_year_2026_27.dart' in t and 'AcademicYear2026Card' not in t.split('class _CalendarHomePageState')[1]:
        t = re.sub(r"\nimport 'academic_year_2026_27\.dart';", '', t, count=1)
    if crlf:
        t = t.replace('\n', '\r\n')
    out = os.path.join(OUT, REL)
    os.makedirs(os.path.dirname(out), exist_ok=True)
    with open(out, 'w', encoding='utf-8', newline='') as f:
        f.write(t)
    print(REL)


try:
    main()
except PatchError as e:
    print('ERRORE: ' + REL + ': ' + str(e), file=sys.stderr)
    sys.exit(2)
