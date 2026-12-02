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
      return Icons.emoji_events_outlined;
    case 'challenger':
      return Icons.sports_kabaddi_outlined;
    case 'fair_play':
      return Icons.handshake_outlined;
    case 'friendship':
      return Icons.people_alt_outlined;
    case 'perfect':
      return Icons.gps_fixed_rounded;
    case 'lightning':
      return Icons.bolt_rounded;
    case 'explorer':
      return Icons.explore_outlined;
    case 'streak':
      return Icons.local_fire_department_outlined;
    default:
      return Icons.task_alt_rounded;
  }
}

/// Bronzo, argento, oro, platino.
Color badgeLevelColor(int level) {
  switch (level) {
    case 1:
      return const Color(0xFFCD8A4E);
    case 2:
      return const Color(0xFFC9D1DB);
    case 3:
      return AppColors.amber;
    case 4:
      return AppColors.cyanAccent;
    default:
      return AppColors.pureWhite.withValues(alpha: 0.30);
  }
}

String badgeLevelName(int level) =>
    const <String>['Da sbloccare', 'Bronzo', 'Argento', 'Oro', 'Platino'][level.clamp(0, 4)];

/// Un badge: icona nel cerchio del colore del livello, nome e conteggio.
class GameBadgeTile extends StatelessWidget {
  const GameBadgeTile({super.key, required this.badge, this.compact = false});

  final Map<String, dynamic> badge;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final int level = (badge['level'] as num? ?? 0).toInt();
    final int count = (badge['count'] as num? ?? 0).toInt();
    final Object? next = badge['next'];
    final Color color = badgeLevelColor(level);
    final String partner = badge['partner_name']?.toString() ?? '';
    final String subtitle = level == 0
        ? (next != null ? '$count / $next' : '')
        : (partner.isNotEmpty ? '$partner · ×$count' : '×$count');
    return Tooltip(
      message: '${badgeLevelName(level)}${next != null ? ' · prossimo livello a $next' : ''}',
      child: Opacity(
        opacity: level == 0 ? 0.45 : 1,
        child: Container(
          padding: EdgeInsets.all(compact ? 10 : 12),
          decoration: BoxDecoration(
            color: AppColors.brandNightBlue.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: level == 0 ? 0.15 : 0.45)),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
            Container(
              width: compact ? 38 : 44,
              height: compact ? 38 : 44,
              decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.16)),
              child: Icon(badgeIcon(badge['code']?.toString() ?? ''), color: color, size: compact ? 20 : 23),
            ),
            const SizedBox(height: 8),
            Text(badge['name']?.toString() ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.pureWhite, fontSize: 12, fontWeight: FontWeight.w700)),
            if (subtitle.isNotEmpty) ...<Widget>[
              const SizedBox(height: 2),
              Text(subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.pureWhite.withValues(alpha: 0.55), fontSize: 10.5)),
            ],
          ]),
        ),
      ),
    );
  }
}

/// Griglia dei badge: 3 colonne sul telefono, fino a 6 su PC.
class GameBadgeGrid extends StatelessWidget {
  const GameBadgeGrid({super.key, required this.badges, this.compact = false});

  final List<Map<String, dynamic>> badges;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (BuildContext context, BoxConstraints box) {
      final int columns = (box.maxWidth / 130).floor().clamp(3, 6);
      final double width = ((box.maxWidth - (columns - 1) * 10) / columns).floorToDouble();
      return Wrap(spacing: 10, runSpacing: 10, children: <Widget>[
        for (final Map<String, dynamic> badge in badges)
          SizedBox(width: width, child: GameBadgeTile(badge: badge, compact: compact)),
      ]);
    });
  }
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
