// Esercitazioni: il punteggio dello studente (totale, posizione, punti della settimana).
// I punti arrivano dai quiz in modalità «Quiz» (correzione alla consegna) e dagli accessi giornalieri.
// Server: BE/routes/game.py (GET /game/me), regole in BE/services/game_scoring.py.
import 'package:flutter/material.dart';

import 'package:fe/theme/app_palette.dart';

import '../../services/api_service.dart';

class GameScoreCard extends StatefulWidget {
  const GameScoreCard({super.key});

  @override
  State<GameScoreCard> createState() => _GameScoreCardState();
}

class _GameScoreCardState extends State<GameScoreCard> {
  Map<String, dynamic>? _data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final Map<String, dynamic> data = await ApiService().getGameSummary();
      if (mounted) setState(() => _data = data);
    } catch (_) {
      // Senza punteggio la sezione funziona lo stesso.
    }
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, dynamic>? data = _data;
    if (data == null) return const SizedBox.shrink();
    final p = context.palette;
    final int week = (data['week_points'] as num? ?? 0).toInt();
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.eleganceMidnight,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.skyBlue.withValues(alpha: 0.2)),
      ),
      child: Row(children: <Widget>[
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          Text('Il tuo punteggio', style: TextStyle(color: p.pureWhite.withValues(alpha: 0.6), fontSize: 12)),
          Text('${data['points'] ?? 0}',
              style: TextStyle(color: p.adminAmber, fontSize: 30, fontWeight: FontWeight.w800)),
        ]),
        const Spacer(),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: <Widget>[
          Text('${data['rank'] ?? '-'}° in classifica',
              style: TextStyle(color: p.pureWhite, fontSize: 14, fontWeight: FontWeight.w600)),
          if (week > 0)
            Text('+$week questa settimana', style: TextStyle(color: p.adminGreen, fontSize: 12)),
        ]),
      ]),
    );
  }
}
