// Sfide degli ospiti (BE: routes/game_guest_challenges.py, services/guest_challenges.py).
// Ospite: nickname (salvato sul dispositivo) → avversario (lista o casuale) → percorso e materia o Casuale
// (SubjectSelection) → 12 domande qui sotto → esito. Ogni sfida ha un codice segreto che resta solo su questo
// dispositivo, mandato nell'intestazione X-Guest-Token. L'ospite non prende punti; l'utente sì.
// Utente: «Le mie sfide → Ospiti» con Accetta (stesse 12 domande) e Rifiuta.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../../services/auth_session.dart';
import '../../theme/nightTheme.dart';
import 'game_widgets.dart';

const String _guestBase = 'https://dmi-student-lab.vercel.app/game/guest-challenges';

List<Map<String, dynamic>> _maps(Object? raw) => (raw as List? ?? const <dynamic>[])
    .whereType<Map>()
    .map((Map item) => Map<String, dynamic>.from(item))
    .toList();

class GuestChallengeApi {
  static Map<String, String> _headers({String? guestToken, bool auth = false}) {
    final Map<String, String> headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };
    if (guestToken != null) headers['X-Guest-Token'] = guestToken;
    if (auth) {
      final String? token = AuthSession.instance.accessToken;
      if (token == null || token.trim().isEmpty) throw Exception('Accedi per vedere le sfide.');
      headers['Authorization'] = 'Bearer ${token.trim()}';
    }
    return headers;
  }

  static dynamic _decode(http.Response response, String fallback) {
    dynamic body;
    if (response.body.trim().isNotEmpty) {
      try {
        body = jsonDecode(utf8.decode(response.bodyBytes));
      } catch (_) {
        body = null;
      }
    }
    if (response.statusCode >= 200 && response.statusCode < 300) return body;
    if (body is Map && body['detail'] is String && (body['detail'] as String).trim().isNotEmpty) {
      throw Exception((body['detail'] as String).trim());
    }
    throw Exception(fallback);
  }

  static Future<List<Map<String, dynamic>>> players({String query = ''}) async {
    final Uri uri = Uri.parse('$_guestBase/players').replace(queryParameters: <String, String>{'q': query});
    final dynamic data = _decode(await http.get(uri, headers: _headers()), 'Giocatori non disponibili.');
    return _maps((data as Map?)?['players']);
  }

  static Future<Map<String, dynamic>> randomPlayer() async {
    final dynamic data =
        _decode(await http.get(Uri.parse('$_guestBase/players/random'), headers: _headers()), 'Nessun avversario.');
    return Map<String, dynamic>.from(data as Map);
  }

  static Future<Map<String, dynamic>> create({
    required String nickname,
    required int opponentId,
    required Map<String, dynamic> config,
  }) async {
    final http.Response response = await http.post(
      Uri.parse('$_guestBase/challenges'),
      headers: _headers(),
      body: jsonEncode(<String, dynamic>{'nickname': nickname, 'opponent_id': opponentId, 'config': config}),
    );
    return Map<String, dynamic>.from(_decode(response, 'Sfida non inviata.') as Map);
  }

  static Future<Map<String, dynamic>> complete(int id, String token, Map<String, String?> answers) async {
    final http.Response response = await http.post(
      Uri.parse('$_guestBase/challenges/$id/complete'),
      headers: _headers(guestToken: token),
      body: jsonEncode(<String, dynamic>{
        'answers': <Map<String, dynamic>>[
          for (final MapEntry<String, String?> e in answers.entries)
            <String, dynamic>{'question_id': e.key, 'selected_option_id': e.value},
        ],
      }),
    );
    return Map<String, dynamic>.from(_decode(response, 'Consegna non riuscita.') as Map);
  }

  static Future<Map<String, dynamic>> view(int id, String token) async {
    final http.Response response =
        await http.get(Uri.parse('$_guestBase/challenges/$id'), headers: _headers(guestToken: token));
    return Map<String, dynamic>.from(_decode(response, 'Sfida non disponibile.') as Map);
  }

  static Future<List<Map<String, dynamic>>> received() async {
    final dynamic data = _decode(
        await http.get(Uri.parse('$_guestBase/received'), headers: _headers(auth: true)), 'Sfide non disponibili.');
    return _maps((data as Map?)?['challenges']);
  }

  static Future<Map<String, dynamic>> accept(int id) async {
    final dynamic data = _decode(
        await http.post(Uri.parse('$_guestBase/received/$id/accept'), headers: _headers(auth: true)),
        'Sfida non disponibile.');
    return Map<String, dynamic>.from((data as Map)['attempt'] as Map);
  }

  static Future<void> decline(int id) async {
    _decode(await http.post(Uri.parse('$_guestBase/received/$id/decline'), headers: _headers(auth: true)),
        'Sfida non rifiutata.');
  }
}

/// Nickname e sfide dell'ospite: solo su questo dispositivo.
class GuestChallengeStore {
  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const String _nickKey = 'studentlab_guest_nickname_v1';
  static const String _listKey = 'studentlab_guest_challenges_v1';

  static Future<String?> nickname() async {
    try {
      final String? value = await _storage.read(key: _nickKey);
      return value == null || value.trim().isEmpty ? null : value.trim();
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveNickname(String value) async {
    try {
      await _storage.write(key: _nickKey, value: value.trim());
    } catch (_) {}
  }

  static Future<List<Map<String, dynamic>>> all() async {
    try {
      final String? raw = await _storage.read(key: _listKey);
      if (raw == null || raw.isEmpty) return <Map<String, dynamic>>[];
      return _maps(jsonDecode(raw));
    } catch (_) {
      return <Map<String, dynamic>>[];
    }
  }

  static Future<void> add(Map<String, dynamic> item) async {
    final List<Map<String, dynamic>> items = await all();
    items.removeWhere((Map<String, dynamic> e) => '${e['id']}' == '${item['id']}');
    items.insert(0, item);
    try {
      await _storage.write(key: _listKey, value: jsonEncode(items.take(30).toList()));
    } catch (_) {}
  }
}

/// Chiede il nickname la prima volta (o per cambiarlo); null se l'ospite annulla.
Future<String?> askGuestNickname(BuildContext context, {String? initial}) async {
  final TextEditingController controller = TextEditingController(text: initial ?? '');
  final RegExp valid = RegExp(r"^[0-9A-Za-zÀ-ÖØ-öø-ÿ _.\-']{2,24}$");
  final String? value = await showDialog<String>(
    context: context,
    builder: (BuildContext dialogContext) => StatefulBuilder(
      builder: (BuildContext context, StateSetter setLocal) {
        final String text = controller.text.trim().replaceAll(RegExp(r'\s+'), ' ');
        final bool ok = valid.hasMatch(text);
        return AlertDialog(
          title: const Text('Nickname'),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: 24,
            onChanged: (_) => setLocal(() {}),
            decoration: const InputDecoration(border: OutlineInputBorder()),
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Annulla')),
            FilledButton(
              onPressed: ok ? () => Navigator.pop(dialogContext, text) : null,
              child: const Text('Continua'),
            ),
          ],
        );
      },
    ),
  );
  if (value != null) await GuestChallengeStore.saveNickname(value);
  return value;
}

String _scopeLabel(Map? config) {
  if (config == null) return '';
  final String scope = switch (config['scope']) {
    'universita' => 'Università',
    'tutti' => 'Cultura generale e università',
    _ => 'Cultura generale',
  };
  if (config['mode'] != 'materia') return 'Casuale · $scope';
  final List<String> subjects =
      _maps(config['selections']).map((Map<String, dynamic> s) => subjectLabel(s['subject'])).toList();
  return subjects.isEmpty ? scope : subjects.join(', ');
}

// ---------------------------------------------------------------- l'ospite gioca

class GuestChallengePlayPage extends StatefulWidget {
  const GuestChallengePlayPage({
    super.key,
    required this.challengeId,
    required this.token,
    required this.questions,
    required this.opponent,
  });

  final int challengeId;
  final String token;
  final List<Map<String, dynamic>> questions;
  final String opponent;

  @override
  State<GuestChallengePlayPage> createState() => _GuestChallengePlayPageState();
}

class _GuestChallengePlayPageState extends State<GuestChallengePlayPage> {
  int _index = 0;
  final Map<String, String?> _answers = <String, String?>{};
  bool _sending = false;

  Map<String, dynamic> get _question => widget.questions[_index];
  String get _qid => '${_question['id_question']}';

  Future<void> _next() async {
    if (_index < widget.questions.length - 1) {
      setState(() => _index++);
      return;
    }
    setState(() => _sending = true);
    try {
      final Map<String, String?> answers = <String, String?>{
        for (final Map<String, dynamic> q in widget.questions) '${q['id_question']}': _answers['${q['id_question']}'],
      };
      final Map<String, dynamic> data = await GuestChallengeApi.complete(widget.challengeId, widget.token, answers);
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
        builder: (_) => GuestChallengeResultPage(challengeId: widget.challengeId, token: widget.token, initial: data),
      ));
    } catch (error) {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(gameError(error, 'Consegna non riuscita'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<Map<String, dynamic>> options = _maps(_question['option']);
    final String? selected = _answers[_qid];
    final bool last = _index == widget.questions.length - 1;
    return Scaffold(
      backgroundColor: AppColors.darkElegance,
      appBar: AppBar(
        backgroundColor: AppColors.brandNightBlue,
        foregroundColor: AppColors.pureWhite,
        elevation: 0,
        title: Text('Sfida a ${widget.opponent} · ${_index + 1}/${widget.questions.length}'),
      ),
      body: SafeArea(
        child: gameBody(ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), children: <Widget>[
          LinearProgressIndicator(
            value: (_index + 1) / widget.questions.length,
            backgroundColor: AppColors.skyBlue.withValues(alpha: 0.12),
          ),
          const SizedBox(height: 18),
          Text('${_question['text'] ?? ''}',
              style: TextStyle(color: AppColors.pureWhite, fontSize: 17, fontWeight: FontWeight.w700, height: 1.35)),
          const SizedBox(height: 16),
          for (final Map<String, dynamic> option in options)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                onTap: _sending ? null : () => setState(() => _answers[_qid] = '${option['id']}'),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: selected == '${option['id']}'
                        ? AppColors.skyBlue.withValues(alpha: 0.16)
                        : AppColors.eleganceMidnight,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: selected == '${option['id']}'
                          ? AppColors.skyBlue
                          : AppColors.skyBlue.withValues(alpha: 0.12),
                      width: selected == '${option['id']}' ? 2 : 1,
                    ),
                  ),
                  child: Text('${option['text'] ?? ''}', style: TextStyle(color: AppColors.pureWhite, fontSize: 14.5)),
                ),
              ),
            ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _sending ? null : _next,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.socialBlue,
              foregroundColor: AppColors.pureWhite,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
            ),
            icon: _sending
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Icon(last ? Icons.flag_rounded : Icons.arrow_forward_rounded),
            label: Text(last ? 'Consegna' : 'Avanti'),
          ),
        ])),
      ),
    );
  }
}

// ---------------------------------------------------------------- esito per l'ospite

class GuestChallengeResultPage extends StatefulWidget {
  const GuestChallengeResultPage({super.key, required this.challengeId, required this.token, this.initial});

  final int challengeId;
  final String token;
  final Map<String, dynamic>? initial;

  @override
  State<GuestChallengeResultPage> createState() => _GuestChallengeResultPageState();
}

class _GuestChallengeResultPageState extends State<GuestChallengeResultPage> {
  Map<String, dynamic>? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _data = widget.initial;
    if (_data == null) _load();
  }

  Future<void> _load() async {
    try {
      final Map<String, dynamic> data = await GuestChallengeApi.view(widget.challengeId, widget.token);
      if (mounted) setState(() => _data = data);
    } catch (error) {
      if (mounted) setState(() => _error = gameError(error, 'Sfida non disponibile'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, dynamic>? data = _data;
    return Scaffold(
      backgroundColor: AppColors.darkElegance,
      appBar: AppBar(
        backgroundColor: AppColors.brandNightBlue,
        foregroundColor: AppColors.pureWhite,
        elevation: 0,
        title: const Text('Esito'),
        actions: <Widget>[IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded))],
      ),
      body: SafeArea(
        child: gameBody(data == null
            ? Center(
                child: _error == null
                    ? const CircularProgressIndicator()
                    : Text(_error!, style: TextStyle(color: AppColors.pureWhite)))
            : _content(data)),
      ),
    );
  }

  Widget _content(Map<String, dynamic> data) {
    final int total = int.tryParse('${data['questions']}') ?? 12;
    final String status = '${data['status']}';
    final String other = switch (status) {
      'completed' => '${data['opponent_correct'] ?? 0}/$total',
      'declined' => 'ha rifiutato',
      'expired' => 'non ha giocato',
      _ => 'deve giocare',
    };
    final String? result = data['result']?.toString();
    final List<Map<String, dynamic>> review = _maps(data['review']);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), children: <Widget>[
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.eleganceMidnight,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.skyBlue.withValues(alpha: 0.2)),
        ),
        child: Column(children: <Widget>[
          if (result != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                switch (result) { 'win' => 'Hai vinto', 'loss' => 'Hai perso', _ => 'Pareggio' },
                style: TextStyle(color: AppColors.amber, fontSize: 18, fontWeight: FontWeight.w800),
              ),
            ),
          Row(children: <Widget>[
            Expanded(child: _side('${data['nickname'] ?? ''}', '${data['guest_correct'] ?? 0}/$total')),
            Expanded(child: _side('${data['opponent'] ?? ''}', other)),
          ]),
          if (status == 'pending' || status == 'accepted')
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(hoursLeft(data['expires_at']?.toString()),
                  style: TextStyle(color: AppColors.pureWhite.withValues(alpha: 0.55), fontSize: 12)),
            ),
        ]),
      ),
      const SizedBox(height: 14),
      for (final Map<String, dynamic> item in review)
        Card(
          color: AppColors.eleganceMidnight,
          margin: const EdgeInsets.only(bottom: 8),
          child: ExpansionTile(
            leading: Icon(item['is_correct'] == true ? Icons.check_circle_rounded : Icons.cancel_rounded,
                color: item['is_correct'] == true ? AppColors.greenAccent : AppColors.redAccent),
            title: Text('${item['text'] ?? ''}', style: TextStyle(color: AppColors.pureWhite, fontSize: 14)),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _line('Tua risposta', item['selected_option_text']?.toString() ?? '—'),
              _line('Risposta giusta', item['correct_option_text']?.toString() ?? ''),
              if ((item['formal_explanation'] ?? '').toString().isNotEmpty)
                _line('Definizione formale', '${item['formal_explanation']}'),
              if ((item['informal_explanation'] ?? '').toString().isNotEmpty)
                _line('Spiegazione informale', '${item['informal_explanation']}'),
              if ((item['correct_answer_explanation'] ?? '').toString().isNotEmpty)
                _line('Perché', '${item['correct_answer_explanation']}'),
            ],
          ),
        ),
    ]);
  }

  Widget _side(String name, String value) => Column(children: <Widget>[
        Text(name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: AppColors.pureWhite.withValues(alpha: 0.7), fontSize: 13)),
        const SizedBox(height: 4),
        Text(value, style: TextStyle(color: AppColors.pureWhite, fontSize: 22, fontWeight: FontWeight.w800)),
      ]);

  Widget _line(String label, String text) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          Text(label, style: TextStyle(color: AppColors.skyBlue, fontSize: 12, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(text, style: TextStyle(color: AppColors.pureWhite.withValues(alpha: 0.85), fontSize: 13.5, height: 1.4)),
        ]),
      );
}

// ---------------------------------------------------------------- «Le mie sfide» dell'ospite

class GuestMyChallengesPage extends StatefulWidget {
  const GuestMyChallengesPage({super.key});

  @override
  State<GuestMyChallengesPage> createState() => _GuestMyChallengesPageState();
}

class _GuestMyChallengesPageState extends State<GuestMyChallengesPage> {
  List<Map<String, dynamic>> _items = <Map<String, dynamic>>[];
  final Map<String, Map<String, dynamic>> _views = <String, Map<String, dynamic>>{};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final List<Map<String, dynamic>> items = await GuestChallengeStore.all();
    final List<Map<String, dynamic>?> views = await Future.wait(items.map((Map<String, dynamic> item) async {
      final int? id = int.tryParse('${item['id']}');
      if (id == null) return null;
      try {
        return await GuestChallengeApi.view(id, '${item['token']}');
      } catch (_) {
        return null;
      }
    }));
    if (!mounted) return;
    setState(() {
      _items = items;
      _views.clear();
      for (int i = 0; i < items.length; i++) {
        final Map<String, dynamic>? view = views[i];
        if (view != null) _views['${items[i]['id']}'] = view;
      }
      _loading = false;
    });
  }

  Future<void> _open(Map<String, dynamic> item) async {
    final int? id = int.tryParse('${item['id']}');
    if (id == null) return;
    final Map<String, dynamic>? view = _views['$id'];
    final String token = '${item['token']}';
    final List<Map<String, dynamic>> toPlay = _maps(view?['play_questions']);
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => view?['status'] == 'playing' && toPlay.isNotEmpty
          ? GuestChallengePlayPage(
              challengeId: id, token: token, questions: toPlay, opponent: '${view?['opponent'] ?? ''}')
          : GuestChallengeResultPage(challengeId: id, token: token, initial: view),
    ));
    if (mounted) _load();
  }

  String _status(Map<String, dynamic>? view) {
    if (view == null) return 'Non disponibile';
    final String total = '${view['questions'] ?? 12}';
    return switch ('${view['status']}') {
      'playing' => 'Da consegnare',
      'pending' || 'accepted' => 'In attesa · ${hoursLeft(view['expires_at']?.toString())}',
      'completed' =>
        '${switch ('${view['result']}') { 'win' => 'Vinta', 'loss' => 'Persa', _ => 'Pareggio' }} · ${view['guest_correct']}/$total a ${view['opponent_correct']}/$total',
      'declined' => 'Rifiutata',
      'expired' => 'Scaduta · ${view['guest_correct'] ?? 0}/$total',
      _ => '',
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.darkElegance,
      appBar: AppBar(
        backgroundColor: AppColors.brandNightBlue,
        foregroundColor: AppColors.pureWhite,
        elevation: 0,
        title: const Text('Le mie sfide'),
        actions: <Widget>[IconButton(onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh_rounded))],
      ),
      body: SafeArea(
        child: gameBody(_loading
            ? const Center(child: CircularProgressIndicator())
            : _items.isEmpty
                ? Center(child: Icon(Icons.sports_kabaddi_outlined, size: 48, color: AppColors.skyBlue))
                : ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), children: <Widget>[
                    for (final Map<String, dynamic> item in _items)
                      Card(
                        color: AppColors.eleganceMidnight,
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          onTap: () => _open(item),
                          leading: userAvatar('student'),
                          title: Text('${_views['${item['id']}']?['opponent'] ?? item['opponent'] ?? ''}',
                              style: TextStyle(color: AppColors.pureWhite, fontWeight: FontWeight.w700)),
                          subtitle: Text(
                            <String>[
                              _scopeLabel(_views['${item['id']}']?['config'] as Map?),
                              _status(_views['${item['id']}']),
                            ].where((String s) => s.isNotEmpty).join(' · '),
                            style: TextStyle(color: AppColors.pureWhite.withValues(alpha: 0.6), fontSize: 12),
                          ),
                          trailing: Icon(Icons.chevron_right_rounded, color: AppColors.pureWhite.withValues(alpha: 0.35)),
                        ),
                      ),
                  ])),
      ),
    );
  }
}

// ---------------------------------------------------------------- utente: sfide ricevute dagli ospiti

class GuestChallengesReceivedPage extends StatefulWidget {
  const GuestChallengesReceivedPage({super.key});

  @override
  State<GuestChallengesReceivedPage> createState() => _GuestChallengesReceivedPageState();
}

class _GuestChallengesReceivedPageState extends State<GuestChallengesReceivedPage> {
  List<Map<String, dynamic>> _items = <Map<String, dynamic>>[];
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final List<Map<String, dynamic>> items = await GuestChallengeApi.received();
      if (mounted) setState(() => _items = items);
    } catch (error) {
      if (mounted) setState(() => _error = gameError(error, 'Sfide non disponibili'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _play(Map<String, dynamic> item) async {
    final int? id = int.tryParse('${item['id']}');
    if (id == null || _busy) return;
    setState(() => _busy = true);
    try {
      final Map<String, dynamic> attempt = await GuestChallengeApi.accept(id);
      if (!mounted) return;
      await openChallengeAttempt(context, attempt);
    } catch (error) {
      _show(gameError(error, 'Sfida non disponibile'));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        await _load();
      }
    }
  }

  Future<void> _decline(Map<String, dynamic> item) async {
    final int? id = int.tryParse('${item['id']}');
    if (id == null || _busy) return;
    setState(() => _busy = true);
    try {
      await GuestChallengeApi.decline(id);
    } catch (error) {
      _show(gameError(error, 'Sfida non rifiutata'));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        await _load();
      }
    }
  }

  void _show(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  String _status(Map<String, dynamic> item) {
    return switch ('${item['status']}') {
      'pending' => 'Da giocare · ${hoursLeft(item['expires_at']?.toString())}',
      'accepted' => item['to_play'] == true ? 'Da finire' : 'In corso',
      'completed' =>
        '${switch ('${item['result']}') { 'win' => 'Vinta', 'loss' => 'Persa', _ => 'Pareggio' }} · ${item['opponent_correct']} a ${item['guest_correct']}',
      'declined' => 'Rifiutata',
      'expired' => 'Scaduta',
      _ => '',
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.darkElegance,
      appBar: AppBar(
        backgroundColor: AppColors.brandNightBlue,
        foregroundColor: AppColors.pureWhite,
        elevation: 0,
        title: const Text('Sfide degli ospiti'),
        actions: <Widget>[IconButton(onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh_rounded))],
      ),
      body: SafeArea(
        child: gameBody(_loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Text(_error!, style: TextStyle(color: AppColors.pureWhite)))
                : _items.isEmpty
                    ? Center(child: Icon(Icons.sports_kabaddi_outlined, size: 48, color: AppColors.skyBlue))
                    : ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), children: <Widget>[
                        for (final Map<String, dynamic> item in _items) _card(item),
                      ])),
      ),
    );
  }

  Widget _card(Map<String, dynamic> item) {
    final bool toPlay = item['to_play'] == true;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.eleganceMidnight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.skyBlue.withValues(alpha: toPlay ? 0.45 : 0.12)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
        Text('${item['nickname'] ?? ''} (ospite)',
            style: TextStyle(color: AppColors.pureWhite, fontWeight: FontWeight.w700, fontSize: 15)),
        const SizedBox(height: 4),
        Text(
          <String>[_scopeLabel(item['config'] as Map?), '12 domande', _status(item)]
              .where((String s) => s.isNotEmpty)
              .join(' · '),
          style: TextStyle(color: AppColors.pureWhite.withValues(alpha: 0.6), fontSize: 12),
        ),
        if (toPlay) ...<Widget>[
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy ? null : () => _play(item),
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(item['status'] == 'pending' ? 'Accetta' : 'Continua'),
          ),
          if (item['status'] == 'pending') ...<Widget>[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _decline(item),
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.redAccent),
              icon: const Icon(Icons.close_rounded),
              label: const Text('Rifiuta'),
            ),
          ],
        ],
      ]),
    );
  }
}
