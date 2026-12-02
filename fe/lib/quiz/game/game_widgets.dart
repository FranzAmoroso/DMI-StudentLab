// Sfide e badge: pezzi in comune (badge «In arrivo» che oscilla, icone e colori dei badge,
// apertura del quiz di una sfida con la schermata dei quiz che c'è già).
import 'package:flutter/material.dart';

import '../../social/admin/academic_catalog_tools.dart' show catalogErrorText;
import '../../theme/nightTheme.dart';
import '../../widgets/studentlab_coming_soon_badge.dart';
import '../quiz.dart';

/// Larghezza massima dei contenuti su PC, tablet e laptop.
const double kGameMaxWidth = 860;

Widget gameBody(Widget child, {double maxWidth = kGameMaxWidth}) {
  return Center(
    child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child),
  );
}

String gameError(Object error, String fallback) => catalogErrorText(error, fallback);

/// Lo stesso movimento del badge «IN ARRIVO» della home (Simulazione esame).
class WiggleComingSoonBadge extends StatefulWidget {
  const WiggleComingSoonBadge({super.key, this.seed = 0});

  final int seed;

  @override
  State<WiggleComingSoonBadge> createState() => _WiggleComingSoonBadgeState();
}

class _WiggleComingSoonBadgeState extends State<WiggleComingSoonBadge> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 760 + (widget.seed % 4) * 90),
  );

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(Duration(milliseconds: widget.seed * 115), () {
      if (mounted) _controller.repeat(reverse: true);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: const StudentLabComingSoonBadge(),
      builder: (BuildContext context, Widget? child) {
        final double t = Curves.easeInOut.transform(_controller.value);
        return Transform.translate(
          offset: Offset(-1.6 + 3.2 * t, 0),
          child: Transform.rotate(angle: -0.025 + 0.050 * t, child: child),
        );
      },
    );
  }
}

IconData badgeIcon(String code) {
  switch (code) {
    case 'wins':
      return Icons.emoji_events_rounded;
    case 'challenger':
      return Icons.sports_kabaddi_rounded;
    case 'fair_play':
      return Icons.handshake_rounded;
    case 'friendship':
      return Icons.people_alt_rounded;
    case 'perfect':
      return Icons.gps_fixed_rounded;
    case 'lightning':
      return Icons.bolt_rounded;
    case 'explorer':
      return Icons.explore_rounded;
    case 'streak':
      return Icons.local_fire_department_rounded;
    default:
      return Icons.task_alt_rounded;
  }
}

/// Colore del medaglione: preso dal tema attivo, così cambia con il tema scelto.
Color badgeColor(String code) {
  switch (code) {
    case 'wins':
      return AppColors.socialBlue;
    case 'challenger':
      return AppColors.orangeAccent;
    case 'fair_play':
      return AppColors.greenAccent;
    case 'friendship':
      return AppColors.purpleAccent;
    case 'perfect':
      return AppColors.royalIndigo;
    case 'lightning':
      return AppColors.amber;
    case 'explorer':
      return AppColors.cyanAccent;
    case 'streak':
      return AppColors.redAccent;
    default:
      return AppColors.skyBlue;
  }
}

/// Anello e pastiglia del livello (bronzo, argento, oro, platino) con i colori del tema.
Color badgeLevelColor(int level) {
  switch (level) {
    case 1:
      return AppColors.orangeAccent;
    case 2:
      return AppColors.white70;
    case 3:
      return AppColors.amber;
    case 4:
      return AppColors.cyanAccent;
    default:
      return AppColors.slateGrey;
  }
}

String badgeLevelName(int level) =>
    const <String>['Da sbloccare', 'Bronzo', 'Argento', 'Oro', 'Platino'][level.clamp(0, 4)];

String badgeDescription(String code) {
  switch (code) {
    case 'wins':
      return 'Sfide vinte';
    case 'challenger':
      return 'Sfide lanciate';
    case 'fair_play':
      return 'Sfide ricevute e giocate';
    case 'friendship':
      return 'Sfide con la stessa persona';
    case 'perfect':
      return 'Quiz con tutte le risposte giuste';
    case 'lightning':
      return 'Bonus velocità pieno';
    case 'explorer':
      return 'Materie diverse con punti';
    case 'streak':
      return 'Giorni di fila';
    default:
      return 'Risposte giuste in totale';
  }
}

const List<double> _grey = <double>[
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
  0, 0, 0, 1, 0,
];

/// Medaglione stile GitHub: disco con il colore del badge, anello del livello e «×2 ×3 ×4».
class GameBadgeMedal extends StatelessWidget {
  const GameBadgeMedal({super.key, required this.badge, this.size = 56, this.onTap});

  final Map<String, dynamic> badge;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final String code = badge['code']?.toString() ?? '';
    final int level = (badge['level'] as num? ?? 0).toInt();
    final Color color = badgeColor(code);
    final Color ring = badgeLevelColor(level);
    final Color deep = AppColors.eleganceDeepNavy;
    Widget disc = Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.065),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: ring,
        boxShadow: <BoxShadow>[
          BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: size * 0.1, offset: Offset(0, size * 0.05)),
        ],
      ),
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            center: const Alignment(-0.35, -0.45),
            radius: 0.95,
            colors: <Color>[color, Color.lerp(color, deep, 0.7)!],
          ),
          border: Border.all(color: AppColors.pureWhite.withValues(alpha: 0.18), width: size * 0.02),
        ),
        child: Icon(badgeIcon(code), color: AppColors.pureWhite, size: size * 0.44),
      ),
    );
    if (level == 0) {
      disc = Opacity(opacity: 0.5, child: ColorFiltered(colorFilter: const ColorFilter.matrix(_grey), child: disc));
    }
    return Tooltip(
      message: '${badge['name'] ?? ''} · ${badgeLevelName(level)}',
      child: InkWell(
        onTap: onTap ?? () => showGameBadgeDetail(context, badge),
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: size + 6,
          height: size + 4,
          child: Stack(clipBehavior: Clip.none, children: <Widget>[
            disc,
            if (level >= 2)
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: size * 0.09, vertical: size * 0.015),
                  decoration: BoxDecoration(
                    color: ring,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AppColors.darkElegance, width: 2),
                  ),
                  child: Text('×$level',
                      style: TextStyle(
                          color: AppColors.eleganceObsidian, fontSize: size * 0.19, fontWeight: FontWeight.w800)),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

String _dayLabel(String? iso) {
  final DateTime? value = DateTime.tryParse(iso ?? '')?.toLocal();
  if (value == null) return '';
  const List<String> months = <String>['gennaio', 'febbraio', 'marzo', 'aprile', 'maggio', 'giugno', 'luglio',
    'agosto', 'settembre', 'ottobre', 'novembre', 'dicembre'];
  return '${value.day} ${months[value.month - 1]} ${value.year}';
}

/// Dettaglio: medaglione grande, i 4 livelli con le soglie e la data di ogni livello sbloccato.
Future<void> showGameBadgeDetail(BuildContext context, Map<String, dynamic> badge) {
  final String code = badge['code']?.toString() ?? '';
  final int level = (badge['level'] as num? ?? 0).toInt();
  final int count = (badge['count'] as num? ?? 0).toInt();
  final List<int> levels =
      (badge['levels'] as List? ?? const <dynamic>[]).map((dynamic v) => (v as num).toInt()).toList();
  final List<String> dates = (badge['level_dates'] as List? ?? const <dynamic>[]).map((dynamic v) => '$v').toList();
  final String partner = badge['partner_name']?.toString() ?? '';
  return showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) => Dialog(
      backgroundColor: AppColors.eleganceMidnight,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 26, 22, 18),
          child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
            GameBadgeMedal(badge: badge, size: 116, onTap: () {}),
            const SizedBox(height: 14),
            Text(level > 0 ? '${badge['name']} · ${badgeLevelName(level)}' : '${badge['name']}',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.pureWhite, fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(partner.isNotEmpty ? '${badgeDescription(code)} · $partner' : badgeDescription(code),
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.pureWhite.withValues(alpha: 0.6), fontSize: 13)),
            const SizedBox(height: 4),
            Text('$count', style: TextStyle(color: badgeLevelColor(level), fontSize: 22, fontWeight: FontWeight.w800)),
            if (levels.isNotEmpty) ...<Widget>[
              const SizedBox(height: 14),
              Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: <Widget>[
                for (int i = 0; i < levels.length; i++)
                  Opacity(
                    opacity: i < level ? 1 : 0.4,
                    child: Container(
                      width: 82,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.brandNightBlue,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: i < level ? badgeLevelColor(i + 1) : AppColors.skyBlue.withValues(alpha: 0.1)),
                      ),
                      child: Column(children: <Widget>[
                        Text(badgeLevelName(i + 1),
                            style: TextStyle(
                                color: badgeLevelColor(i + 1), fontWeight: FontWeight.w800, fontSize: 12.5)),
                        Text('${levels[i]}',
                            style: TextStyle(color: AppColors.pureWhite.withValues(alpha: 0.75), fontSize: 12)),
                      ]),
                    ),
                  ),
              ]),
            ],
            if (dates.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              for (int i = dates.length - 1; i >= 0; i--)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: AppColors.skyBlue.withValues(alpha: 0.08))),
                  ),
                  child: Row(children: <Widget>[
                    Expanded(
                      child: Text(
                          '${badgeLevelName(i + 1)}${i < levels.length ? ' · ${levels[i]}' : ''}',
                          style: TextStyle(color: AppColors.pureWhite.withValues(alpha: 0.8), fontSize: 13)),
                    ),
                    Text(_dayLabel(dates[i]),
                        style: TextStyle(color: AppColors.pureWhite.withValues(alpha: 0.55), fontSize: 12.5)),
                  ]),
                ),
            ],
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Chiudi')),
            ),
          ]),
        ),
      ),
    ),
  );
}

/// Apre il quiz di una sfida con la schermata dei quiz che c'è già (timer e correzione alla consegna).
Future<void> openChallengeAttempt(BuildContext context, Map<String, dynamic> attempt) async {
  final int? attemptId = int.tryParse('${attempt['attempt_id']}');
  final List<Map<String, dynamic>> questions = (attempt['questions'] as List? ?? const <dynamic>[])
      .whereType<Map>()
      .map((Map item) => Map<String, dynamic>.from(item))
      .toList();
  if (attemptId == null || questions.isEmpty) {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Il quiz della sfida non è disponibile.')));
    return;
  }
  final DateTime? startedAt = DateTime.tryParse(attempt['started_at']?.toString() ?? '');
  await Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => QuizPage.assigned(
      attemptId: attemptId,
      department: attempt['department']?.toString() ?? '',
      course: attempt['course']?.toString() ?? '',
      sub: attempt['subject']?.toString() ?? '',
      assignedQuestions: questions,
      timeLimitSeconds: int.tryParse('${attempt['time_limit_seconds']}'),
      assignedStartedAt: startedAt?.toLocal(),
      executionMode: attempt['execution_mode']?.toString() ?? 'simulation',
      externalActivityPolicy: attempt['external_activity_policy']?.toString() ?? 'disabled',
    ),
  ));
}

String subjectLabel(Object? raw) {
  final String value = raw?.toString().replaceAll('_', ' ').trim() ?? '';
  if (value.isEmpty) return '';
  return value[0].toUpperCase() + value.substring(1);
}

String weightLabel(Object? weight) {
  final num value = weight is num ? weight : num.tryParse('$weight') ?? 1;
  return '×${value.toStringAsFixed(value == value.roundToDouble() ? 0 : 1).replaceAll('.', ',')}';
}

String relativeDay(String? iso) {
  final DateTime? value = DateTime.tryParse(iso ?? '')?.toLocal();
  if (value == null) return '';
  final DateTime now = DateTime.now();
  final int days = DateTime(now.year, now.month, now.day).difference(DateTime(value.year, value.month, value.day)).inDays;
  if (days <= 0) return 'oggi';
  if (days == 1) return 'ieri';
  if (days < 7) return '$days giorni fa';
  return '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';
}

String hoursLeft(String? iso) {
  final DateTime? value = DateTime.tryParse(iso ?? '')?.toLocal();
  if (value == null) return '';
  final Duration left = value.difference(DateTime.now());
  if (left.isNegative) return 'scaduta';
  if (left.inHours >= 1) return 'scade tra ${left.inHours} h';
  return 'scade tra ${left.inMinutes.clamp(1, 59)} min';
}
