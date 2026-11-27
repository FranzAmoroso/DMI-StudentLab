#!/usr/bin/env python3
"""StudentLab · Promozione a docente: modifiche ai file esistenti.

Uso: python3 patch_promozione.py <radice progetto> <cartella di uscita>
Scrive in <uscita> solo i file da cambiare (percorsi relativi alla radice).
Se un punto atteso non c'è si ferma senza scrivere niente. Idempotente.
"""
import os
import re
import sys

ROOT, OUT = sys.argv[1], sys.argv[2]
changed = {}


class PatchError(Exception):
    pass


def read(rel):
    with open(os.path.join(ROOT, rel), encoding='utf-8', newline='') as f:
        return f.read()


def nl_of(t):
    return '\r\n' if '\r\n' in t else '\n'


def fix(block, nl):
    return block.replace('\r\n', '\n').replace('\n', nl)


def once(t, old, new, what):
    if t.count(old) != 1:
        raise PatchError('non trovo (una sola volta): ' + what)
    return t.replace(old, new, 1)


# ---------------------------------------------------------------- BE/main.py
def patch_main():
    rel = 'BE/main.py'
    t = read(rel)
    nl = nl_of(t)
    if 'teacher_promotion_router' in t:
        return
    if 'app.include_router(' not in t:
        raise PatchError('BE/main.py: non trovo app.include_router')
    t = t.rstrip('\r\n') + nl + nl + fix('''# Promozione a docente: richiesta dello studente dal profilo, decisione dell'admin.
from routes.teacher_promotion import router as teacher_promotion_router  # noqa: E402
app.include_router(teacher_promotion_router)
''', nl)
    changed[rel] = t


# ---------------------------------------------------------------- migrazione: down_revision = head attuale
def patch_migration():
    versions = os.path.join(ROOT, 'BE/alembic/versions')
    if not os.path.isdir(versions):
        raise PatchError('non trovo BE/alembic/versions')
    revs, downs = {}, set()
    for name in os.listdir(versions):
        if not name.endswith('.py'):
            continue
        with open(os.path.join(versions, name), encoding='utf-8') as f:
            src = f.read()
        m = re.search(r"^revision\s*(?::\s*str\s*)?=\s*['\"]([^'\"]+)['\"]", src, re.M)
        if not m:
            continue
        revs[m.group(1)] = name
        d = re.search(r"^down_revision\s*(?::[^=]*)?=\s*(.+)$", src, re.M)
        if d:
            downs.update(re.findall(r"['\"]([^'\"]+)['\"]", d.group(1)))
    if 'b941teacherpromo' in revs:
        return
    heads = sorted(set(revs) - downs)
    if len(heads) != 1:
        raise PatchError('alembic ha %d head (%s): sistemale prima con «alembic heads»' % (len(heads), ', '.join(heads)))
    here = os.path.dirname(os.path.abspath(__file__))
    with open(os.path.join(here, 'files/BE/alembic/versions/b941teacher_promotion.py'), encoding='utf-8') as f:
        src = f.read()
    changed['BE/alembic/versions/b941teacher_promotion.py'] = src.replace('__DOWN_REVISION__', heads[0])


# ---------------------------------------------------------------- teacher_assignment_page.dart: modalità «solo scelta»
def patch_assignment_page():
    rel = 'fe/lib/social/widgets/teacher_assignment_page.dart'
    t = read(rel)
    nl = nl_of(t)
    if 'selectOnly' in t:
        return
    t = once(t, '  final TeacherAssignment? assignment;' + nl,
             '  final TeacherAssignment? assignment;' + nl + nl +
             '  /// Solo scelta (es. «Diventa docente»): non salva, restituisce' + nl +
             "  /// {'subject': SocialSubject, 'offering': SubjectOffering?}." + nl +
             '  final bool selectOnly;' + nl,
             'campo assignment di TeacherAssignmentEditorPage')
    t = once(t, '    this.assignment,' + nl + '  });' + nl + nl + nl + '  @override' + nl + '  State<TeacherAssignmentEditorPage>',
             '    this.assignment,' + nl + '    this.selectOnly = false,' + nl + '  });' + nl + nl + nl +
             '  @override' + nl + '  State<TeacherAssignmentEditorPage>',
             'costruttore di TeacherAssignmentEditorPage')
    start = t.find('  Future<void> _save() async {')
    if start < 0:
        raise PatchError('non trovo _save in teacher_assignment_page.dart')
    m = re.compile(r"(\n[ \t]*if \(subject == null\) \{\s*_showMessage\(\s*'Seleziona una materia\.',\s*\);\s*return;\s*\}\r?\n)").search(t, start)
    if not m:
        raise PatchError('non trovo il controllo «Seleziona una materia» in _save')
    insert = fix('''
    if (widget.selectOnly) {
      Navigator.pop(context, <String, Object?>{
        'subject': subject,
        'offering': _selectedOffering,
      });
      return;
    }
''', nl)
    t = t[:m.end()] + insert + t[m.end():]
    changed[rel] = t


# ---------------------------------------------------------------- edit_social_profile_page.dart: «Diventa docente»
def patch_profile():
    rel = 'fe/lib/social/widgets/edit_social_profile_page.dart'
    t = read(rel)
    nl = nl_of(t)
    if 'TeacherPromotionPage' in t:
        return
    t = once(t, "import 'manage_profile_subjects_page.dart';",
             "import 'manage_profile_subjects_page.dart';" + nl +
             "import '../teacher/teacher_promotion_page.dart';", 'import manage_profile_subjects_page')
    anchor = "                    }, child: const Text('Richiedi')),"
    i = t.find(anchor)
    if i < 0 or t.count(anchor) != 1:
        raise PatchError('non trovo il pulsante «Richiedi» del Tutoraggio UNICT')
    j = t.find(')', i + len(anchor))  # chiude ListTile
    j = t.find(',', j) + 1
    j = t.find('\n', j) + 1
    tile = fix('''            Divider(color: AppColors.pureWhite.withOpacity(0.06)),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.cast_for_education_outlined, color: AppColors.teacherIndigo),
              title: Text('Diventa docente', style: TextStyle(color: AppColors.pureWhite)),
              subtitle: Text(
                _user.teacherVerificationStatus == TeacherVerificationStatus.pending
                    ? 'Richiesta in verifica: attendi la decisione.'
                    : 'Insegni una materia? Chiedi di diventare docente e avere l’Area docente.',
                style: TextStyle(color: AppColors.white70),
              ),
              trailing: Icon(Icons.chevron_right_rounded, color: AppColors.white54),
              onTap: _saving
                  ? null
                  : () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const TeacherPromotionPage()),
                      ),
            ),
''', nl)
    t = t[:j] + tile + t[j:]
    changed[rel] = t


# ---------------------------------------------------------------- admin_panel_page.dart: riquadro «Promozioni a docente»
def patch_admin_panel():
    rel = 'fe/lib/social/admin/admin_panel_page.dart'
    t = read(rel)
    nl = nl_of(t)
    if 'AdminTeacherPromotionsPage' in t:
        return
    t = once(t, "import 'admin_teachers_page.dart';",
             "import 'admin_teachers_page.dart';" + nl + "import 'admin_teacher_promotions_page.dart';",
             'import admin_teachers_page')
    m = re.search(r"\n([ \t]*)_AdminModuleCard\(\s*icon: Icons\.cast_for_education_outlined,\s*title: 'Docenti',", t)
    if not m:
        raise PatchError("admin_panel_page.dart: non trovo il riquadro «Docenti»")
    ind = m.group(1)
    card = fix(f'''
{ind}_AdminModuleCard(
{ind}  icon: Icons.upgrade_rounded,
{ind}  title: 'Promozioni a docente',
{ind}  description: 'Studenti che chiedono di diventare docenti: approva o rifiuta.',
{ind}  onTap: () => _openProtectedPage(const AdminTeacherPromotionsPage()),
{ind}),''', nl)
    t = t[:m.start()] + card + t[m.start():]
    changed[rel] = t


try:
    patch_main()
    patch_migration()
    patch_assignment_page()
    patch_profile()
    patch_admin_panel()
except PatchError as e:
    print('ERRORE:', e, file=sys.stderr)
    sys.exit(2)

for rel, text in changed.items():
    if os.path.exists(os.path.join(ROOT, rel)) and '\r\n' in read(rel):
        text = re.sub(r'\r*\n', '\r\n', text)
    path = os.path.join(OUT, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w', encoding='utf-8', newline='') as f:
        f.write(text)
    print(rel)
