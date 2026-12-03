// Lancia una sfida con le modalità: avversario (della tua categoria, cercato o casuale), poi Casuale o Materia,
// Cultura generale o Università, Stesse domande o Pari peso, oppure le materie e gli argomenti. Sempre 12 domande.
// Con [counterChallengeId] la stessa pagina manda una controproposta.
// Server: BE/routes/game_challenge_modes.py.
import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../social/widgets/social_user_profile_page.dart';
import '../../theme/nightTheme.dart';
import 'challenge_result_page.dart';
import 'game_widgets.dart';
import 'launch_challenge_page.dart' show ChallengeSubject;

class ChallengeSetupPage extends StatefulWidget {
  const ChallengeSetupPage({
    super.key,
    this.opponentId,
    this.opponentName,
    this.opponentRole,
    this.initialSubject,
    this.counterChallengeId,
  });

  final int? opponentId;
  final String? opponentName;
  final String? opponentRole;
  final ChallengeSubject? initialSubject;
  final int? counterChallengeId;

  @override
  State<ChallengeSetupPage> createState() => _ChallengeSetupPageState();
}

class _ChallengeSetupPageState extends State<ChallengeSetupPage> {
  final ApiService _api = ApiService();
  final TextEditingController _query = TextEditingController();
  Timer? _debounce;
  List<Map<String, dynamic>> _players = <Map<String, dynamic>>[];
  bool _loadingPlayers = true;
  Map<String, dynamic>? _opponent;
  Map<String, dynamic>? _setup;
  bool _loadingSetup = false;
  String _mode = 'casuale';
  String _scope = 'cultura';
  String _pick = 'stesse';
  final Map<String, Set<String>> _chosen = <String, Set<String>>{};
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.opponentId != null) {
        _choose(<String, dynamic>{
          'id': widget.opponentId,
          'name': widget.opponentName ?? '',
          'role': widget.opponentRole,
        });
      }
      _loadPlayers();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  Future<void> _loadPlayers([String query = '']) async {
    setState(() => _loadingPlayers = true);
    try {
      final List<Map<String, dynamic>> rows = await _api.getChallengePlayers(query: query);
      if (mounted && _query.text.trim() == query.trim()) setState(() => _players = rows);
    } catch (error) {
      _show(gameError(error, 'Giocatori non disponibili'));
    } finally {
      if (mounted) setState(() => _loadingPlayers = false);
    }
  }

  void _onQuery(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _loadPlayers(value.trim().length >= 2 ? value : ''));
  }

  Future<void> _randomOpponent() async {
    try {
      final Map<String, dynamic> player = await _api.getRandomChallengePlayer();
      if (mounted) _choose(player);
    } catch (error) {
      _show(gameError(error, 'Nessun avversario disponibile'));
    }
  }

  Future<void> _choose(Map<String, dynamic> player) async {
    final int? id = int.tryParse('${player['id']}');
    if (id == null) return;
    setState(() {
      _opponent = player;
      _setup = null;
      _loadingSetup = true;
      _chosen.clear();
    });
    try {
      final Map<String, dynamic> setup = await _api.getChallengeSetup(id);
      if (!mounted) return;
      setState(() {
        _setup = setup;
        final bool university = (setup['scopes'] as Map?)?['universita'] == true;
        if (!university) _scope = 'cultura';
        if (setup['pari_peso'] != true && _pick == 'pari_peso') _pick = 'stesse';
      });
    } catch (error) {
      _show(gameError(error, 'Sfida non disponibile'));
    } finally {
      if (mounted) setState(() => _loadingSetup = false);
    }
  }

  Future<void> _openProfile(Map<String, dynamic> player) async {
    final int? id = int.tryParse('${player['id']}');
    if (id == null) return;
    try {
      final user = await _api.getSocialUser(id);
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SocialUserProfilePage(user: user)));
    } catch (error) {
      _show(gameError(error, 'Profilo non disponibile'));
    }
  }

  bool get _universityAllowed => (_setup?['scopes'] as Map?)?['universita'] == true;
  bool get _pariPesoAllowed => _scope == 'universita' && _setup?['pari_peso'] == true;

  List<Map<String, dynamic>> get _materie {
    final Map<String, dynamic>? setup = _setup;
    final String key = _scope == 'cultura' ? 'culture_materie' : 'university_materie';
    final Object? raw = setup == null ? null : setup[key];
    return ((raw as List?) ?? const <dynamic>[])
        .whereType<Map>()
        .map((Map item) => Map<String, dynamic>.from(item))
        .toList();
  }

  String _key(Map<String, dynamic> m) => ChallengeSubjectsPicker.keyOf(m);

  Map<String, dynamic> get _config => <String, dynamic>{
        'mode': _mode,
        'scope': _scope,
        if (_mode == 'casuale') 'pick': _pariPesoAllowed ? _pick : 'stesse',
        if (_mode == 'materia')
          'selections': <Map<String, dynamic>>[
            for (final Map<String, dynamic> m in _materie)
              if (_chosen.containsKey(_key(m)))
                <String, dynamic>{
                  'department': m['department'],
                  'course': m['course'],
                  'subject': m['subject'],
                  'arguments': _chosen[_key(m)]!.toList(),
                },
          ],
      };

  bool get _ready =>
      _opponent != null && _setup != null && !_sending && (_mode == 'casuale' || _chosen.isNotEmpty);

  Future<void> _launch() async {
    final int? opponentId = int.tryParse('${_opponent?['id']}');
    if (opponentId == null) return;
    setState(() => _sending = true);
    try {
      final Map<String, dynamic> data = widget.counterChallengeId != null
          ? await _api.counterChallenge(widget.counterChallengeId!, _config)
          : await _api.createChallengeWithConfig(opponentId, _config);
      final Map<String, dynamic> attempt = Map<String, dynamic>.from(data['attempt'] as Map? ?? const <String, dynamic>{});
      final int? challengeId = int.tryParse('${(data['challenge'] as Map?)?['id']}');
      if (!mounted) return;
      await openChallengeAttempt(context, attempt);
      if (!mounted) return;
      if (challengeId != null) {
        await Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(builder: (_) => ChallengeResultPage(challengeId: challengeId)));
      } else {
        Navigator.of(context).pop();
      }
    } catch (error) {
      _show(gameError(error, 'Sfida non inviata'));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _show(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message), backgroundColor: AppColors.brandNightBlue));
  }

  @override
  Widget build(BuildContext context) {
    final String title = widget.counterChallengeId != null
        ? 'Cambia proposta'
        : _opponent == null
            ? 'Lancia una sfida'
            : 'Sfida a ${_opponent!['name'] ?? ''}';
    return Scaffold(
      backgroundColor: AppColors.darkElegance,
      appBar: AppBar(
        backgroundColor: AppColors.brandNightBlue,
        foregroundColor: AppColors.pureWhite,
        elevation: 0,
        title: Text(title),
      ),
      body: SafeArea(
        child: gameBody(
          _opponent == null ? _playersView() : _modeView(),
          maxWidth: 760,
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- avversario

  Widget _playersView() {
    return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), children: <Widget>[
      TextField(
        controller: _query,
        onChanged: _onQuery,
        style: TextStyle(color: AppColors.pureWhite),
        decoration: InputDecoration(
          hintText: 'Cerca per nome',
          hintStyle: TextStyle(color: AppColors.pureWhite.withValues(alpha: 0.42)),
          prefixIcon: Icon(Icons.search_rounded, color: AppColors.skyBlue),
          filled: true,
          fillColor: AppColors.brandNightBlue,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        ),
      ),
      const SizedBox(height: 10),
      _OptionTile(
        icon: Icons.casino_outlined,
        title: 'Avversario casuale',
        selected: false,
        onTap: _randomOpponent,
      ),
      const SizedBox(height: 6),
      if (_loadingPlayers)
        const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
      else
        for (final Map<String, dynamic> player in _players)
          _PlayerTile(
            player: player,
            onTap: () => _choose(player),
            onProfile: () => _openProfile(player),
          ),
    ]);
  }

  // ---------------------------------------------------------------- modalità

  Widget _modeView() {
    final Map<String, dynamic> opponent = _opponent!;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), children: <Widget>[
      _PlayerTile(
        player: opponent,
        onTap: widget.opponentId != null || widget.counterChallengeId != null
            ? null
            : () => setState(() {
                  _opponent = null;
                  _setup = null;
                }),
        onProfile: () => _openProfile(opponent),
        trailing: widget.opponentId != null || widget.counterChallengeId != null
            ? null
            : Icon(Icons.swap_horiz_rounded, color: AppColors.skyBlue),
      ),
      if (_loadingSetup)
        const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
      else if (_setup != null) ...<Widget>[
        _step(1, 'Modalità'),
        _segmented(<(String, IconData, String)>[
          ('casuale', Icons.casino_outlined, 'Casuale'),
          ('materia', Icons.menu_book_rounded, 'Materia'),
        ], _mode, (String value) => setState(() => _mode = value)),
        _step(2, 'Ambito'),
        _segmented(<(String, IconData, String)>[
          ('cultura', Icons.public_rounded, 'Cultura generale'),
          if (_universityAllowed) ('universita', Icons.school_outlined, 'Università'),
        ], _scope, (String value) => setState(() {
              _scope = value;
              _chosen.clear();
            })),
        if (_mode == 'casuale') ...<Widget>[
          _step(3, 'Domande'),
          _OptionTile(
            icon: Icons.drag_handle_rounded,
            title: 'Stesse domande',
            selected: !_pariPesoAllowed || _pick == 'stesse',
            onTap: () => setState(() => _pick = 'stesse'),
          ),
          if (_pariPesoAllowed)
            _OptionTile(
              icon: Icons.balance_rounded,
              title: 'Pari peso',
              selected: _pick == 'pari_peso',
              onTap: () => setState(() => _pick = 'pari_peso'),
            ),
        ] else ...<Widget>[
          _step(3, 'Materie e argomenti'),
          ChallengeSubjectsPicker(
            materie: _materie,
            chosen: _chosen,
            onChanged: () => setState(() {}),
          ),
        ],
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: _ready ? _launch : null,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.socialBlue,
            foregroundColor: AppColors.pureWhite,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
          ),
          icon: _sending
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.play_arrow_rounded),
          label: Text(widget.counterChallengeId != null ? 'Proponi e gioca' : 'Lancia e gioca'),
        ),
      ],
    ]);
  }

  Widget _step(int number, String label) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 18, 2, 10),
        child: Row(children: <Widget>[
          CircleAvatar(
            radius: 11,
            backgroundColor: AppColors.skyBlue.withValues(alpha: 0.18),
            child: Text('$number', style: TextStyle(color: AppColors.skyBlue, fontSize: 11, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 8),
          Text(label, style: TextStyle(color: AppColors.pureWhite, fontSize: 15, fontWeight: FontWeight.w700)),
        ]),
      );

  Widget _segmented(List<(String, IconData, String)> items, String value, ValueChanged<String> onChanged) {
    return Row(children: <Widget>[
      for (int i = 0; i < items.length; i++) ...<Widget>[
        if (i > 0) const SizedBox(width: 8),
        Expanded(
          child: _OptionTile(
            icon: items[i].$2,
            title: items[i].$3,
            selected: value == items[i].$1,
            onTap: () => onChanged(items[i].$1),
            centered: true,
          ),
        ),
      ],
    ]);
  }
}

/// Materie con i loro argomenti: si sceglie una o più materie; nessun argomento scelto = tutti.
class ChallengeSubjectsPicker extends StatelessWidget {
  const ChallengeSubjectsPicker({super.key, required this.materie, required this.chosen, required this.onChanged});

  final List<Map<String, dynamic>> materie;
  final Map<String, Set<String>> chosen;
  final VoidCallback onChanged;

  static String keyOf(Map<String, dynamic> m) => '${m['department']}|${m['course']}|${m['subject']}';

  @override
  Widget build(BuildContext context) {
    return Column(children: <Widget>[
      for (final Map<String, dynamic> m in materie) _subject(m),
    ]);
  }

  Widget _subject(Map<String, dynamic> m) {
    final String key = keyOf(m);
    final bool on = chosen.containsKey(key);
    final List<String> arguments =
        (m['arguments'] as List? ?? const <dynamic>[]).map((Object? a) => '$a').where((String a) => a.isNotEmpty).toList();
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: on ? AppColors.skyBlue.withValues(alpha: 0.10) : AppColors.eleganceMidnight,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: on ? AppColors.skyBlue.withValues(alpha: 0.55) : AppColors.skyBlue.withValues(alpha: 0.12)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        CheckboxListTile(
          value: on,
          dense: true,
          controlAffinity: ListTileControlAffinity.leading,
          activeColor: AppColors.skyBlue,
          title: Text(subjectLabel(m['subject']),
              style: TextStyle(color: AppColors.pureWhite, fontWeight: FontWeight.w700, fontSize: 14)),
          subtitle: m['weight'] == null
              ? null
              : Text(weightLabel(m['weight']), style: TextStyle(color: AppColors.amber, fontSize: 11.5)),
          onChanged: (bool? value) {
            if (value == true) {
              chosen[key] = <String>{};
            } else {
              chosen.remove(key);
            }
            onChanged();
          },
        ),
        if (on && arguments.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: Wrap(spacing: 6, runSpacing: 6, children: <Widget>[
              for (final String argument in arguments)
                FilterChip(
                  label: Text(argument, style: const TextStyle(fontSize: 12)),
                  selected: chosen[key]!.contains(argument),
                  onSelected: (bool selected) {
                    if (selected) {
                      chosen[key]!.add(argument);
                    } else {
                      chosen[key]!.remove(argument);
                    }
                    onChanged();
                  },
                ),
            ]),
          ),
      ]),
    );
  }
}

/// Le materie e gli argomenti di chi accetta («Accetta con le mie materie»).
Future<List<Map<String, dynamic>>?> pickChallengeSelections(
    BuildContext context, List<Map<String, dynamic>> materie) {
  final Map<String, Set<String>> chosen = <String, Set<String>>{};
  return Navigator.of(context).push<List<Map<String, dynamic>>>(MaterialPageRoute<List<Map<String, dynamic>>>(
    builder: (BuildContext pageContext) => StatefulBuilder(
      builder: (BuildContext context, StateSetter setLocal) => Scaffold(
        backgroundColor: AppColors.darkElegance,
        appBar: AppBar(
          backgroundColor: AppColors.brandNightBlue,
          foregroundColor: AppColors.pureWhite,
          elevation: 0,
          title: const Text('Le mie materie'),
        ),
        body: SafeArea(
          child: gameBody(
            ListView(padding: const EdgeInsets.all(16), children: <Widget>[
              ChallengeSubjectsPicker(materie: materie, chosen: chosen, onChanged: () => setLocal(() {})),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: chosen.isEmpty
                    ? null
                    : () => Navigator.of(pageContext).pop(<Map<String, dynamic>>[
                          for (final Map<String, dynamic> m in materie)
                            if (chosen.containsKey(ChallengeSubjectsPicker.keyOf(m)))
                              <String, dynamic>{
                                'department': m['department'],
                                'course': m['course'],
                                'subject': m['subject'],
                                'arguments': chosen[ChallengeSubjectsPicker.keyOf(m)]!.toList(),
                              },
                        ]),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.socialBlue,
                  foregroundColor: AppColors.pureWhite,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                ),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Accetta e gioca'),
              ),
            ]),
            maxWidth: 760,
          ),
        ),
      ),
    ),
  ));
}

class _OptionTile extends StatelessWidget {
  const _OptionTile(
      {required this.icon, required this.title, required this.selected, required this.onTap, this.centered = false});

  final IconData icon;
  final String title;
  final bool selected;
  final VoidCallback? onTap;
  final bool centered;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: selected ? AppColors.skyBlue.withValues(alpha: 0.14) : AppColors.eleganceMidnight,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
                color: selected ? AppColors.skyBlue : AppColors.skyBlue.withValues(alpha: 0.12),
                width: selected ? 2 : 1),
          ),
          child: Row(
            mainAxisAlignment: centered ? MainAxisAlignment.center : MainAxisAlignment.start,
            children: <Widget>[
              Icon(icon, size: 20, color: AppColors.skyBlue),
              const SizedBox(width: 10),
              Flexible(
                child: Text(title,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: AppColors.pureWhite,
                        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                        fontSize: 13.5)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlayerTile extends StatelessWidget {
  const _PlayerTile({required this.player, required this.onTap, required this.onProfile, this.trailing});

  final Map<String, dynamic> player;
  final VoidCallback? onTap;
  final VoidCallback onProfile;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final String course = player['course']?.toString() ?? '';
    final String category = player['class_name']?.toString() ?? '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.eleganceMidnight,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.skyBlue.withValues(alpha: 0.12)),
          ),
          child: Row(children: <Widget>[
            InkWell(
              onTap: onProfile,
              customBorder: const CircleBorder(),
              child: userAvatar(player['role'], radius: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                Text(player['name']?.toString() ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: AppColors.pureWhite, fontWeight: FontWeight.w700, fontSize: 14)),
                if (course.isNotEmpty || category.isNotEmpty)
                  Text(<String>[if (category.isNotEmpty) category, if (course.isNotEmpty) course].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AppColors.pureWhite.withValues(alpha: 0.55), fontSize: 11.5)),
              ]),
            ),
            IconButton(
              onPressed: onProfile,
              icon: Icon(Icons.person_outline_rounded, color: AppColors.skyBlue),
            ),
            if (trailing != null) trailing!,
          ]),
        ),
      ),
    );
  }
}
