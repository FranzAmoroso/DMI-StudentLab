#!/usr/bin/env python3
"""StudentLab · Admin Panel per argomento: «Da fare» in cima e sezioni per argomento.

Uso: python3 patch_admin.py <cartella fe> <cartella di uscita>
Scrive in <uscita> solo i file da cambiare; se un punto atteso manca si ferma
senza scrivere niente. Rilanciato dopo l'installazione non cambia niente.
Funziona sul pannello originale (33 riquadri) anche con «Promozioni a docente».
"""
import os
import re
import sys

FE, OUT = sys.argv[1], sys.argv[2]
REL = 'lib/social/admin/admin_panel_page.dart'


class PatchError(Exception):
    pass


SECTIONS = '''const _AdminSectionTitle(
                    title: 'Da fare',
                    subtitle: 'Tutto ciò che aspetta una decisione: verifiche, domande, recensioni e segnalazioni.',
                  ),
                  const SizedBox(height: 14),
                  _buildTodoGrid(),
                  const SizedBox(height: 30),
                  const _AdminSectionTitle(
                    title: 'Per argomento',
                    subtitle: 'Ogni argomento raccoglie in un punto tutte le sue azioni.',
                  ),
                  const SizedBox(height: 14),
                  _buildTopicsGrid(),
                  const SizedBox(height: 30),'''

GRIDS = r'''Future<void> _openHub({
    required String title,
    required String subtitle,
    required IconData icon,
    required List<AdminHubGroup> groups,
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AdminHubPage(
          title: title,
          subtitle: subtitle,
          icon: icon,
          groups: groups,
          onOpen: _openProtectedPage,
        ),
      ),
    );
  }

  Future<int?> Function() _countOf(Future<List<dynamic>> Function() load) => () async => (await load()).length;

  // ---------------------------------------------------------------- voci condivise
  // Le stesse voci compaiono in «Da fare» (con il contatore) e nella sezione
  // del loro argomento: la pagina aperta è sempre la stessa.

  AdminHubEntry get _promotionsEntry => AdminHubEntry(
        icon: Icons.upgrade_rounded,
        title: 'Promozioni a docente',
        description: 'Studenti che chiedono di diventare docenti.',
        builder: (_) => const AdminTeacherPromotionsPage(),
        count: _countOf(() => TeacherPromotionApiService().adminList()),
      );

  AdminHubEntry get _teachersEntry => AdminHubEntry(
        icon: Icons.cast_for_education_outlined,
        title: 'Docenti',
        description: 'Account docente da verificare.',
        builder: (_) => const AdminTeachersPage(),
        count: _countOf(_apiService.getPendingTeachers),
      );

  AdminHubEntry get _assignmentsEntry => AdminHubEntry(
        icon: Icons.assignment_turned_in_outlined,
        title: 'Insegnamenti dei docenti',
        description: 'Materie dichiarate dai docenti da confermare.',
        builder: (_) => const AdminTeacherAssignmentsPage(),
        count: _countOf(_apiService.getPendingTeacherAssignments),
      );

  AdminHubEntry get _studentsEntry => AdminHubEntry(
        icon: Icons.badge_outlined,
        title: 'Studenti',
        description: 'Richieste di verifica dei profili studente.',
        builder: (_) => const AdminStudentVerificationsPage(),
        count: _countOf(_apiService.getPendingStudentVerifications),
      );

  AdminHubEntry get _tutorsEntry => AdminHubEntry(
        icon: Icons.verified_outlined,
        title: 'Tutor UNICT',
        description: 'Studenti che chiedono il badge di tutor verificato.',
        builder: (_) => const AdminInstitutionalTutorsPage(),
        count: _countOf(_apiService.getPendingInstitutionalTutors),
      );

  AdminHubEntry get _gradesEntry => AdminHubEntry(
        icon: Icons.workspace_premium_outlined,
        title: 'Voti',
        description: 'Voti dichiarati dagli studenti.',
        builder: (_) => const AdminGradesPage(),
        count: _countOf(_apiService.getPendingGrades),
      );

  AdminHubEntry get _pathsEntry => AdminHubEntry(
        icon: Icons.account_balance_outlined,
        title: 'Percorsi accademici',
        description: 'Lauree e percorsi (triennale, magistrale) da verificare.',
        builder: (_) => const AdminAcademicPathsPage(),
        count: _countOf(_apiService.getPendingAcademicPaths),
      );

  AdminHubEntry get _coursesEntry => AdminHubEntry(
        icon: Icons.add_link_rounded,
        title: 'Corsi da associare',
        description: 'Corsi indicati dagli studenti che non sono ancora nel catalogo.',
        builder: (_) => const AdminAcademicCatalogPage(),
      );

  AdminHubEntry get _questionsEntry => AdminHubEntry(
        icon: Icons.quiz_outlined,
        title: 'Domande proposte e segnalate',
        description: 'Proposte degli studenti e domande segnalate: correggi, approva o rifiuta.',
        builder: (_) => const QuestionModerationPage.admin(),
      );

  AdminHubEntry get _faqEntry => AdminHubEntry(
        icon: Icons.live_help_outlined,
        title: 'Domande della community',
        description: 'Domande, risposte e racconti d’esame da controllare prima della pubblicazione.',
        builder: (_) => const AdminFaqModerationPage(),
      );

  AdminHubEntry get _reviewsEntry => AdminHubEntry(
        icon: Icons.rate_review_outlined,
        title: 'Recensioni',
        description: 'Approva, rifiuta e nascondi le recensioni.',
        builder: (_) => const AdminReviewsPage(),
        count: _countOf(_apiService.getPendingReviews),
      );

  AdminHubEntry get _newsReportsEntry => AdminHubEntry(
        icon: Icons.flag_outlined,
        title: 'News segnalate',
        description: 'Segnalazioni degli utenti sulle news pubbliche.',
        builder: (_) => const AdminPublicNewsReportsPage(),
      );

  List<AdminHubEntry> get _reportEntries => <AdminHubEntry>[
        AdminHubEntry(
          icon: Icons.person_off_outlined,
          title: 'Utenti segnalati',
          description: 'Profili segnalati, motivazioni e stato della moderazione.',
          builder: (_) => const AdminUserReportsPage(),
          count: _countOf(_apiService.getPendingUserReports),
        ),
        AdminHubEntry(
          icon: Icons.groups_2_outlined,
          title: 'Gruppi segnalati',
          description: 'Gruppi segnalati e stato della moderazione.',
          builder: (_) => const AdminGroupReportsPage(),
          count: _countOf(_apiService.getPendingGroupReports),
        ),
        AdminHubEntry(
          icon: Icons.report_problem_outlined,
          title: 'Contenuti dei gruppi',
          description: 'Messaggi e file dei gruppi segnalati.',
          builder: (_) => const AdminGroupContentReportsPage(),
          count: _countOf(_apiService.getPendingGroupContentReports),
        ),
        AdminHubEntry(
          icon: Icons.forum_outlined,
          title: 'Bacheche e messaggi',
          description: 'Avvisi, news di gruppo e messaggi privati segnalati, aperti col consenso del segnalante.',
          builder: (_) => const AdminNewsReportsPage(),
        ),
        _newsReportsEntry,
      ];

  // ---------------------------------------------------------------- Da fare
  Widget _buildTodoGrid() {
    return _AdminGrid(
      children: [
        _AdminModuleCard(
          icon: Icons.inbox_outlined,
          title: 'Da fare',
          description: 'Coda unica: verifiche, promozioni, domande, recensioni e segnalazioni, con il numero in attesa.',
          onTap: () => _openHub(
            title: 'Da fare',
            subtitle: 'Tutto ciò che aspetta una decisione. Il numero indica quante richieste sono in attesa.',
            icon: Icons.inbox_outlined,
            groups: [
              AdminHubGroup(title: 'Verifiche e ruoli', entries: [
                _promotionsEntry,
                _teachersEntry,
                _assignmentsEntry,
                _studentsEntry,
                _tutorsEntry,
                _gradesEntry,
                _pathsEntry,
                _coursesEntry,
              ]),
              AdminHubGroup(title: 'Contenuti da approvare', entries: [
                _questionsEntry,
                _faqEntry,
                _reviewsEntry,
              ]),
              AdminHubGroup(title: 'Segnalazioni', entries: _reportEntries),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------- per argomento
  Widget _buildTopicsGrid() {
    return _AdminGrid(
      children: [
        _AdminModuleCard(
          icon: Icons.extension_outlined,
          title: 'Esercizi',
          description: 'Banca domande, proposte e segnalate, assegnazioni di quiz e ripassi, dizionario.',
          onTap: () => _openHub(
            title: 'Esercizi',
            subtitle: 'Tutto ciò che riguarda quiz, ripassi ed esercizi, in un punto solo.',
            icon: Icons.extension_outlined,
            groups: [
              AdminHubGroup(entries: [
                AdminHubEntry(
                  icon: Icons.library_books_outlined,
                  title: 'Banca domande e assegnazioni',
                  description: 'Domande di ogni materia; assegna quiz e piani di ripasso a studenti e gruppi.',
                  builder: (_) => const ExerciseSubjectsPage(adminMode: true),
                ),
                _questionsEntry,
                AdminHubEntry(
                  icon: Icons.menu_book_outlined,
                  title: 'Dizionario',
                  description: 'Termini da moderare, fonti, revisione tra anni e affidamento ai docenti.',
                  builder: (_) => const DictionaryModerationPage(),
                ),
                const AdminHubEntry.comingSoon(
                  icon: Icons.insights_outlined,
                  title: 'Risultati e analisi',
                  description: 'Andamento di quiz e ripassi per materia, corso e anno.',
                ),
                const AdminHubEntry.comingSoon(
                  icon: Icons.timer_outlined,
                  title: 'Simulazione esami',
                  description: 'Tracce, soluzioni e tempi d’esame per materia (oggi dal riquadro in Home).',
                ),
              ]),
            ],
          ),
        ),
        _AdminModuleCard(
          icon: Icons.cloud_outlined,
          title: 'Materiale',
          description: 'Struttura (ateneo → dipartimento → corso → anno → materia), carica, proposte, richieste e spazio.',
          onTap: () => _openProtectedPage(const AdminMaterialStoragePage()),
        ),
        _AdminModuleCard(
          icon: Icons.account_balance_outlined,
          title: 'Istituzione',
          description: 'News, calendario, domande della community, atenei, dipartimenti e corsi.',
          onTap: () => _openHub(
            title: 'Istituzione',
            subtitle: 'Ciò che riguarda l’ateneo e i dipartimenti: comunicazioni, calendario e catalogo dei corsi.',
            icon: Icons.account_balance_outlined,
            groups: [
              AdminHubGroup(title: 'News', entries: [
                AdminHubEntry(
                  icon: Icons.edit_note_rounded,
                  title: 'Pubblica news',
                  description: 'Crea una comunicazione con destinatari accademici.',
                  builder: (_) => const PublicNewsEditorPage.admin(),
                ),
                AdminHubEntry(
                  icon: Icons.fact_check_outlined,
                  title: 'Gestisci news',
                  description: 'Elenco di lavoro (non il feed degli studenti): apri, rimuovi, elimina, blocca autore.',
                  builder: (_) => const AdminNewsManagePage(),
                ),
                _newsReportsEntry,
                const AdminHubEntry.comingSoon(
                  icon: Icons.rss_feed_rounded,
                  title: 'Fonti degli avvisi',
                  description: 'Siti di ateneo e dipartimenti da cui arrivano gli avvisi (oggi DMI e DSBGA).',
                ),
              ]),
              AdminHubGroup(title: 'Calendario e domande', entries: [
                AdminHubEntry(
                  icon: Icons.edit_calendar_outlined,
                  title: 'Calendario accademico',
                  description: 'Lezioni, sessioni, appelli, festività e chiusure; import da PDF, CSV, iCal e web.',
                  builder: (_) => const CalendarHomePage(),
                ),
                _faqEntry,
              ]),
              AdminHubGroup(title: 'Catalogo', entries: [
                _coursesEntry,
                const AdminHubEntry.comingSoon(
                  icon: Icons.domain_add_outlined,
                  title: 'Atenei, dipartimenti e corsi',
                  description: 'Aggiungi un dipartimento o un corso: vale per le materie e per le news.',
                ),
              ]),
            ],
          ),
        ),
        _AdminModuleCard(
          icon: Icons.manage_accounts_outlined,
          title: 'Account',
          description: 'Utenti (disattiva, elimina), verifiche, promozioni a docente, tutor e recensioni.',
          onTap: () => _openHub(
            title: 'Account',
            subtitle: 'Gestione degli account e delle verifiche dei profili.',
            icon: Icons.manage_accounts_outlined,
            groups: [
              AdminHubGroup(title: 'Utenti', entries: [
                AdminHubEntry(
                  icon: Icons.manage_accounts_outlined,
                  title: 'Utenti',
                  description: 'Visualizza, abilita, disabilita ed elimina gli account.',
                  builder: (_) => const AdminUsersPage(),
                ),
                const AdminHubEntry.comingSoon(
                  icon: Icons.person_add_alt_1_outlined,
                  title: 'Crea account',
                  description: 'L’utente riceve l’email per scegliere la password: l’admin non la vede mai.',
                ),
                const AdminHubEntry.comingSoon(
                  icon: Icons.mail_outline_rounded,
                  title: 'Email all’utente',
                  description: 'Richieste e chiarimenti da studentlabdmi@gmail.com, con le risposte nella scheda.',
                ),
              ]),
              AdminHubGroup(title: 'Verifiche', entries: [
                _promotionsEntry,
                _teachersEntry,
                _assignmentsEntry,
                _studentsEntry,
                _tutorsEntry,
                _gradesEntry,
                _pathsEntry,
              ]),
              AdminHubGroup(title: 'Recensioni', entries: [_reviewsEntry]),
            ],
          ),
        ),
        _AdminModuleCard(
          icon: Icons.shield_outlined,
          title: 'Sicurezza',
          description: 'Autorizzazioni e controlli di sicurezza della piattaforma.',
          onTap: () => _openProtectedPage(const AdminSecurityPage()),
        ),
        _AdminModuleCard(
          icon: Icons.developer_mode_outlined,
          title: 'Developer & System',
          description: 'Architettura, repository, flussi e strumenti tecnici StudentLab.',
          onTap: _openDeveloperArea,
        ),
      ],
    );
  }

  '''


def block_end(t, open_brace):
    depth, j = 0, open_brace
    while j < len(t):
        if t[j] == '{':
            depth += 1
        elif t[j] == '}':
            depth -= 1
            if depth == 0:
                return j + 1
        j += 1
    raise PatchError('graffa non chiusa')


def main():
    with open(os.path.join(FE, REL), encoding='utf-8', newline='') as f:
        t = f.read()
    orig = t
    nl = '\r\n' if '\r\n' in t else '\n'
    if '_buildTodoGrid' in t:
        return
    if '_buildContentGrid' in t:
        raise PatchError('c’è già l’Admin Panel v46: annullalo prima (bash studentlab_update_v46/annulla_v46.sh)')
    # 1. sezioni del pannello
    a = re.search(r"const _AdminSectionTitle\(\s*title: 'Pubblicazione e contenuti',", t)
    b = re.search(r"_buildManagementGrid\(\),\s*const SizedBox\(height: 30\),", t)
    if not a or not b or b.start() < a.start():
        raise PatchError('non trovo le sezioni del pannello (Pubblicazione e contenuti … Gestione)')
    t = t[:a.start()] + SECTIONS + t[b.end():]
    # 2. riquadri
    a = re.search(r'Widget _buildPublishingGrid\(\) \{', t)
    b = re.search(r'String _friendlyError\(Object error\) \{', t)
    if not a or not b or b.start() < a.start():
        raise PatchError('non trovo _buildPublishingGrid … _friendlyError')
    t = t[:a.start()] + GRIDS + t[b.start():]
    # 3. funzioni non più usate
    t, n = re.subn(r'\n[ \t]*void _showPending\(String feature\) \{\}[ \t]*\r?\n', '\n', t, count=1)
    if n != 1:
        raise PatchError('non trovo _showPending')
    a = re.search(r'Future<void> _openNewsEditor\(\) async \{', t)
    if a:
        end = block_end(t, t.index('{', a.end() - 1))
        start = t.rfind('\n', 0, a.start()) + 1
        t = t[:start] + t[t.index('\n', end) + 1:]
    t = re.sub(r"if \(pending\)\s*Container\((?:.|\n)*?'DA COLLEGARE',(?:.|\n)*?\)\s*else\s*(Icon\()", r'\1', t, count=1)
    t = re.sub(r'\n[ \t]*final bool pending;[ \t]*\r?\n', '\n', t, count=1)
    t = re.sub(r'\n[ \t]*this\.pending = false,[ \t]*\r?\n', '\n', t, count=1)
    if 'DA COLLEGARE' in t or re.search(r'\bpending\b\s*[,)]', t.split('class _AdminModuleCard')[-1]):
        raise PatchError('non riesco a togliere l’etichetta «DA COLLEGARE» dal riquadro')
    # 4. import
    if "import '../news/institutional_news_page.dart';" not in t:
        raise PatchError("non trovo l'import di institutional_news_page.dart")
    t = t.replace("import '../news/institutional_news_page.dart';",
                  "import 'admin_hub_page.dart';\n\nimport 'admin_news_manage_page.dart';", 1)
    if 'admin_teacher_promotions_page.dart' not in t:
        t = t.replace("import 'admin_teachers_page.dart';",
                      "import 'admin_teachers_page.dart';\nimport 'admin_teacher_promotions_page.dart';", 1)
    if 'teacher_promotion_api_service.dart' not in t:
        t = t.replace("import 'admin_hub_page.dart';",
                      "import 'admin_hub_page.dart';\nimport '../../services/teacher_promotion_api_service.dart';", 1)
    if 'admin_teacher_promotions_page.dart' not in t:
        raise PatchError("non trovo l'import di admin_teachers_page.dart")
    for imp, cls in (("admin_support_sessions_page.dart", 'AdminSupportSessionsPage'),
                     ("admin_profile_error_reports_page.dart", 'AdminProfileErrorReportsPage')):
        if cls not in t:
            t = re.sub(r"\nimport '" + re.escape(imp) + r"';[ \t]*\r?\n", '\n', t, count=1)
    t = re.sub(r'\r*\n', nl, t)
    if t != orig:
        path = os.path.join(OUT, REL)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, 'w', encoding='utf-8', newline='') as f:
            f.write(t)
        print(REL)


try:
    main()
except PatchError as e:
    print('ERRORE: ' + REL + ': ' + str(e), file=sys.stderr)
    sys.exit(2)
