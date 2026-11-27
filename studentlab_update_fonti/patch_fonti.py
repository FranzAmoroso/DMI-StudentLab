#!/usr/bin/env python3
"""StudentLab · Fonti degli avvisi come dati: modifiche ai file esistenti.

Uso: python3 patch_fonti.py <radice progetto> <cartella di uscita>
Scrive in <uscita> solo i file da cambiare (percorsi relativi alla radice).
Se un punto atteso non c'è si ferma senza scrivere niente. Idempotente.
"""
import os
import re
import sys

ROOT, OUT = sys.argv[1], sys.argv[2]
HERE = os.path.dirname(os.path.abspath(__file__))
changed = {}


class PatchError(Exception):
    pass


def read(rel):
    with open(os.path.join(ROOT, rel), encoding='utf-8', newline='') as f:
        return f.read().replace('\r\n', '\n')


def once(t, old, new, what):
    if t.count(old) != 1:
        raise PatchError('non trovo (una sola volta): ' + what)
    return t.replace(old, new, 1)


def once_re(t, pattern, repl, what, flags=0):
    new, n = re.subn(pattern, repl, t, count=1, flags=flags)
    if n != 1:
        raise PatchError('non trovo: ' + what)
    return new


# ------------------------------------------------------------ BE/main.py
def patch_main():
    rel = 'BE/main.py'
    t = read(rel)
    if 'notice_sources_router' in t:
        return
    t = t.rstrip('\n') + '\n\n' + (
        "# Fonti degli avvisi gestite dall'admin (Admin Panel → Istituzione).\n"
        "from routes.notice_sources import router as notice_sources_router  # noqa: E402\n"
        "app.include_router(notice_sources_router)\n")
    changed[rel] = t


# ------------------------------------------------------------ migrazione
def patch_migration():
    versions = os.path.join(ROOT, 'BE/alembic/versions')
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
    if 'b942noticesources' in revs:
        return
    heads = sorted(set(revs) - downs)
    if len(heads) != 1:
        raise PatchError('alembic ha %d head (%s): sistemale prima' % (len(heads), ', '.join(heads)))
    with open(os.path.join(HERE, 'files/BE/alembic/versions/b942notice_sources.py'), encoding='utf-8') as f:
        changed['BE/alembic/versions/b942notice_sources.py'] = f.read().replace('__DOWN_REVISION__', heads[0])


# ------------------------------------------------------------ BE/routes/dmi_external_notice.py
def patch_notice_routes():
    rel = 'BE/routes/dmi_external_notice.py'
    t = read(rel)
    if 'DEFAULT_SOURCES' in t:
        return
    t = once(t, 'from services.news_filter_scope import',
             'from services.notice_sources import load_source_map, public_list\n'
             'from services.news_filter_scope import', 'import news_filter_scope')
    t = once(t, '\nSOURCES = {\n', '\n# Fonti di partenza: si usano se la tabella notice_sources manca o è vuota.\nDEFAULT_SOURCES = {\n',
             'SOURCES = {')
    i = t.index('DEFAULT_SOURCES = {')
    j = t.index('\n}\n', i) + 3
    t = t[:j] + '''SOURCES = DEFAULT_SOURCES


def _refresh_sources(db: Session) -> None:
    """Fonti dal database (Admin → Istituzione → Fonti degli avvisi)."""
    global SOURCES
    SOURCES = load_source_map(db, DEFAULT_SOURCES)

''' + t[j:]
    # elenco: fonti aggiornate prima di filtrare
    t = once_re(t, r'(def list_notices\(.*?\):\n)', lambda m: m.group(1) + '    _refresh_sources(db)\n',
                'def list_notices', flags=re.S)
    # /sources: dal database, con la pagina elenco (serve allo script orario)
    t = once(t, '@router.get("/sources")\ndef notice_sources():\n',
             '@router.get("/sources")\ndef notice_sources(db: Session = Depends(get_db)):\n'
             '    rows = public_list(db)\n    if rows is not None:\n        return rows\n',
             'def notice_sources')
    # sync: fonti aggiornate dopo il controllo del token
    t = once(t, '        raise HTTPException(403, "Sincronizzazione non autorizzata.")\n',
             '        raise HTTPException(403, "Sincronizzazione non autorizzata.")\n    _refresh_sources(db)\n',
             'controllo del token di sincronizzazione')
    changed[rel] = t


# ------------------------------------------------------------ BE/services/dmi_notice_scraper.py
SCRAPER_META = '''

# Fonti lette dall'API (Admin → Istituzione → Fonti degli avvisi).
# Chiave: «ateneo» oppure «<corso senza trattino>_<corso|docente>», es. «l31_corso».
SOURCE_META: dict[str, dict] = {}


def source_key(kind: str, course: str | None) -> str:
    if kind == "ateneo":
        return "ateneo"
    return f"{(course or '').lower().replace('-', '')}_{kind}"


def register_sources(items: list[dict]) -> dict[str, str]:
    """Registra le fonti ricevute da /institutional-notices/sources. Restituisce {chiave: url}."""
    urls: dict[str, str] = {}
    for item in items:
        kind = str(item.get("kind") or "")
        url = str(item.get("listing_url") or "").strip()
        course = (item.get("course") or None)
        parts = urlparse(url)
        if parts.scheme != "https" or not parts.hostname or kind not in {"ateneo", "corso", "docente"}:
            continue
        if kind == "ateneo" and parts.hostname != "www.unict.it":
            continue  # per ora solo le news di UniCT
        if kind != "ateneo" and not course:
            continue
        key = source_key(kind, course)
        SOURCE_META[key] = {
            "host": parts.hostname.lower(),
            "kind": kind,
            "department": item.get("department") or None,
            "course": course,
        }
        urls[key] = url
    return urls
'''


def patch_scraper():
    rel = 'BE/services/dmi_notice_scraper.py'
    t = read(rel)
    if 'SOURCE_META' in t:
        return
    t = once_re(t, r'(\nURLS = \{.*?\n\}\n)', lambda m: m.group(1) + SCRAPER_META, 'URLS = {...}', flags=re.S)
    t = once(t, '''    host = parts.hostname
    if source == "ateneo":''', '''    host = parts.hostname
    meta = SOURCE_META.get(source)
    if meta is not None and source != "ateneo":
        if host != meta["host"]:
            return False
        path = path.removeprefix("/it")
        course_code = str(meta["course"]).lower()
        if meta["kind"] == "docente" and re.fullmatch(r'/avvisi-docente/[^/]+/?', path):
            values = parse_qs(parts.query).get('cdl', [])
            return len(values) == 1 and values[0].strip().lower() == course_code
        return bool(re.match(r'^/corsi/[a-z]{1,4}-\\d{1,3}/avvisi(?:-docente)?/[^/]+', path))
    if source == "ateneo":''', 'inizio di is_notice_url')
    t = once(t, '''                "dipartimento": ("DSBGA" if course == "l13" else "DMI") if source != "ateneo" else None,''',
             '''                "dipartimento": (SOURCE_META[source]["department"] if source in SOURCE_META
                                 else ("DSBGA" if course == "l13" else "DMI")) if source != "ateneo" else None,''',
             'campo dipartimento in scrape_source')
    t = once(t, '''                "corso": (f"LM-{course[2:]}" if course.startswith("lm")''',
             '''                "corso": SOURCE_META[source]["course"] if source in SOURCE_META and source != "ateneo" else
                         (f"LM-{course[2:]}" if course.startswith("lm")''', 'campo corso in scrape_source')
    changed[rel] = t


# ------------------------------------------------------------ BE/scripts/sync_dmi_notices.py
def patch_sync_script():
    rel = 'BE/scripts/sync_dmi_notices.py'
    t = read(rel)
    if 'register_sources' in t:
        return
    t = once(t, 'from services.dmi_notice_scraper import URLS, remove_duplicates, scrape_source  # noqa: E402',
             'from services.dmi_notice_scraper import URLS, register_sources, remove_duplicates, scrape_source  # noqa: E402',
             'import dello scraper')
    t = once(t, '\ndef main() -> int:', '''
def load_sources(endpoint: str) -> dict[str, str]:
    """Fonti attive da /institutional-notices/sources; se non risponde, quelle predefinite."""
    url = endpoint[: -len("/sync")] + "/sources"
    try:
        response = requests.get(url, timeout=30)
        response.raise_for_status()
        data = response.json()
        if isinstance(data, list):
            urls = register_sources([item for item in data if isinstance(item, dict) and item.get("listing_url")])
            if urls:
                print(f"Fonti dal database: {len(urls)}.")
                return urls
    except (requests.RequestException, ValueError) as exc:
        print(f"Elenco delle fonti non disponibile ({type(exc).__name__}).", file=sys.stderr)
    print("Uso le fonti predefinite.", file=sys.stderr)
    return URLS


def main() -> int:''', 'def main')
    t = once(t, '    for source, url in URLS.items():', '    for source, url in load_sources(endpoint).items():',
             'ciclo sulle fonti')
    changed[rel] = t


# ------------------------------------------------------------ fe: servizio news
def patch_news_api():
    rel = 'fe/lib/services/public_news_api_service.dart'
    t = read(rel)
    if 'getNoticeSources' in t:
        return
    t = once(t, '  Future<PublicNewsFeedResult> getFeed({', '''  /// Fonti attive degli avvisi (Admin → Istituzione → Fonti degli avvisi):
  /// dipartimenti e corsi con i loro nomi, per i filtri delle news.
  Future<List<Map<String, dynamic>>> getNoticeSources() async {
    final http.Response response = await http.get(_uri('/institutional-notices/sources'), headers: _headers);
    if (response.statusCode < 200 || response.statusCode >= 300) return const <Map<String, dynamic>>[];
    final dynamic data = jsonDecode(response.body);
    if (data is! List) return const <Map<String, dynamic>>[];
    return data.whereType<Map>().map((Map item) => Map<String, dynamic>.from(item)).toList();
  }

  Future<PublicNewsFeedResult> getFeed({''', 'getFeed in public_news_api_service.dart')
    changed[rel] = t


# ------------------------------------------------------------ fe: pagina news
def patch_news_page():
    rel = 'fe/lib/social/news/institutional_news_page.dart'
    t = read(rel)
    if '_sourceDepartments' in t:
        return
    # 1. stato + caricamento delle fonti
    t = once(t, '''  @override
  void initState() {
    super.initState();
    _session.addListener(_onSessionChanged);
    _applyMyPath();
    _load();
  }''', '''  // Fonti degli avvisi dal server: codice → nome di dipartimenti e corsi.
  Map<String, String> _sourceDepartments = <String, String>{};
  Map<String, String> _sourceCourses = <String, String>{};
  final Map<String, String> _departmentAlias = <String, String>{};

  Future<void> _loadSources() async {
    try {
      final List<Map<String, dynamic>> rows = await _newsApi.getNoticeSources();
      final Map<String, String> departments = <String, String>{};
      final Map<String, String> courses = <String, String>{};
      for (final Map<String, dynamic> row in rows) {
        final String dept = '${row['department'] ?? ''}'.trim();
        final String deptName = '${row['department_name'] ?? ''}'.trim();
        final String course = '${row['course'] ?? ''}'.trim();
        final String courseName = '${row['course_name'] ?? ''}'.trim();
        if (dept.isNotEmpty) {
          _departmentAlias[dept.toLowerCase()] = dept.toLowerCase();
          if (deptName.isNotEmpty) _departmentAlias[deptName.toLowerCase()] = dept.toLowerCase();
          departments[dept.toLowerCase()] = deptName.isEmpty ? dept : deptName;
        }
        if (course.isNotEmpty) {
          courses[course.toLowerCase()] = courseName.isEmpty ? course : courseName;
          _courseDepartment[course.toLowerCase()] = dept.toLowerCase();
        }
      }
      if (!mounted || departments.isEmpty) return;
      setState(() {
        _sourceDepartments = departments;
        _sourceCourses = courses;
      });
    } catch (_) {
      // Senza l'elenco restano i filtri di sempre.
    }
  }

  final Map<String, String> _courseDepartment = <String, String>{};

  @override
  void initState() {
    super.initState();
    _session.addListener(_onSessionChanged);
    _applyMyPath();
    _loadSources();
    _load();
  }''', 'initState della pagina news')
    # 2. filtro degli avvisi: si usano dipartimento e corso dati dal server
    a = t.index('  bool _matchesOfficialNotice(DmiExternalNotice notice) {')
    b = t.index('    final source = Uri.tryParse(notice.sourceUrl ?? notice.originalUrl);', a)
    c = t.index("    final String search = _searchController.text.trim().toLowerCase();", b)
    t = t[:b] + '''    // Dipartimento e corso li decide il server dalla pagina elenco di provenienza.
    final String? noticeCourse = (notice.course ?? '').trim().isEmpty ? null : _courseKey(notice.course!);
    final String? noticeDepartment =
        (notice.department ?? '').trim().isEmpty ? null : _departmentKey(notice.department!);
    if (_selectedCourse != null) {
      if (noticeCourse == null || _courseKey(_selectedCourse!) != noticeCourse) return false;
      if (_selectedDepartment != null &&
          (noticeDepartment == null || _departmentKey(_selectedDepartment!) != noticeDepartment)) {
        return false;
      }
    } else if (_selectedDepartment != null) {
      return false; // Nessun feed ufficiale autonomo per il dipartimento.
    } else if (noticeCourse != null || noticeDepartment != null) {
      return false;
    }
''' + t[c:]
    # 3. dipartimenti e corsi dei filtri
    t = once(t, '''    final Map<String, String> values = {
      'dmi': 'Dipartimento di Matematica e Informatica',
      'dsbga': 'Dipartimento di Scienze Biologiche, Geologiche e Ambientali',
    };''', '''    final Map<String, String> values = _sourceDepartments.isNotEmpty
        ? Map<String, String>.of(_sourceDepartments)
        : <String, String>{
            'dmi': 'Dipartimento di Matematica e Informatica',
            'dsbga': 'Dipartimento di Scienze Biologiche, Geologiche e Ambientali',
          };''', 'dipartimenti predefiniti')
    t = once(t, '''    final Map<String, String> values = {};
    if (_selectedDepartment == null || _departmentKey(_selectedDepartment!) == 'dmi') {''',
             '''    final Map<String, String> values = {};
    if (_sourceCourses.isNotEmpty) {
      _sourceCourses.forEach((String code, String name) {
        if (_selectedDepartment == null ||
            _courseDepartment[code] == _departmentKey(_selectedDepartment!)) {
          values[code] = name;
        }
      });
    } else if (_selectedDepartment == null || _departmentKey(_selectedDepartment!) == 'dmi') {''',
             'corsi predefiniti DMI')
    t = once(t, '''    if (_selectedDepartment == null || _departmentKey(_selectedDepartment!) == 'dsbga') {
      values['l-13'] = 'Scienze Biologiche L-13';
    }''', '''    if (_sourceCourses.isEmpty &&
        (_selectedDepartment == null || _departmentKey(_selectedDepartment!) == 'dsbga')) {
      values['l-13'] = 'Scienze Biologiche L-13';
    }''', 'corsi predefiniti DSBGA')
    # 4. chiavi: alias dalle fonti e codici di corso generici
    t = once(t, '''  String _departmentKey(String value) {
    final String text = value.trim().toLowerCase();''', '''  String _departmentKey(String value) {
    final String text = value.trim().toLowerCase();
    final String? alias = _departmentAlias[text];
    if (alias != null) return alias;''', '_departmentKey')
    t = once(t, '''        text == 'scienze e tecnologie informatiche') return 'l-31';
    return text;''', '''        text == 'scienze e tecnologie informatiche') return 'l-31';
    final RegExpMatch? generic = RegExp(r'\\b(lm|l)[ -]?(\\d{1,3})\\b').firstMatch(text);
    if (generic != null) return '${generic.group(1)}-${generic.group(2)}';
    return text;''', 'fine di _courseKey')
    t = once(t, '''  String _courseLabel(String value) {''', '''  String _courseLabel(String value) {
    final String? fromSources = _sourceCourses[_courseKey(value)];
    if (fromSources != null) return fromSources;''', '_courseLabel')
    # 5. «Apri avviso originale»: l'indirizzo è già stato controllato dal server all'importazione
    t = once(t, "                  !const ['web.dmi.unict.it', 'www.dsbga.unict.it', 'www.unict.it'].contains(url.host)) return;",
             "                  url.host.isEmpty) return;", 'controllo host di «Apri avviso originale»')
    changed[rel] = t


# ------------------------------------------------------------ fe: Admin Panel (se c'è la versione per argomento)
def patch_admin_panel():
    rel = 'fe/lib/social/admin/admin_panel_page.dart'
    t = read(rel)
    if 'AdminNoticeSourcesPage' in t or '_buildTodoGrid' not in t:
        return  # senza l'Admin Panel per argomento la pagina si apre dall'elenco in Istituzione più avanti
    t = once_re(t, r"const AdminHubEntry\.comingSoon\(\s*icon: Icons\.rss_feed_rounded,\s*title: 'Fonti degli avvisi',\s*description: '[^']*',\s*\)",
                '''AdminHubEntry(
                  icon: Icons.rss_feed_rounded,
                  title: 'Fonti degli avvisi',
                  description: 'Pagine elenco dei siti di ateneo, dipartimenti e corsi da cui arrivano gli avvisi.',
                  builder: (_) => const AdminNoticeSourcesPage(),
                )''', 'voce «Fonti degli avvisi» (In arrivo)')
    t = once(t, "import 'admin_news_manage_page.dart';",
             "import 'admin_news_manage_page.dart';\nimport 'admin_notice_sources_page.dart';", 'import admin_news_manage_page')
    changed[rel] = t


try:
    patch_main()
    patch_migration()
    patch_notice_routes()
    patch_scraper()
    patch_sync_script()
    patch_news_api()
    patch_news_page()
    patch_admin_panel()
except PatchError as e:
    print('ERRORE:', e, file=sys.stderr)
    sys.exit(2)

for rel, text in changed.items():
    src = os.path.join(ROOT, rel)
    if os.path.exists(src):
        with open(src, encoding='utf-8', newline='') as f:
            if '\r\n' in f.read():
                text = text.replace('\n', '\r\n')
    path = os.path.join(OUT, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w', encoding='utf-8', newline='') as f:
        f.write(text)
    print(rel)
