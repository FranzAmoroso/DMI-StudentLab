// Profilo: badge delle Esercitazioni e delle sfide (stile GitHub). Sul tuo profilo anche quelli da
// sbloccare; sul profilo di un altro solo quelli ottenuti e il pulsante «Sfida».
// Server: GET /game/badges/{user_id} (BE/routes/game_challenges.py).
import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../theme/nightTheme.dart';
import 'game_widgets.dart';
import 'launch_challenge_page.dart';

class GameBadgesSection extends StatefulWidget {
  const GameBadgesSection({super.key, required this.userId, required this.userName, required this.isOwnProfile});

  final int userId;
  final String userName;
  final bool isOwnProfile;

  @override
  State<GameBadgesSection> createState() => _GameBadgesSectionState();
}

class _GameBadgesSectionState extends State<GameBadgesSection> {
  List<Map<String, dynamic>>? _badges;

  @override
  void initState() {
    super.initState();
    ApiService().getGameBadges(widget.userId).then((List<Map<String, dynamic>> rows) {
      if (mounted) setState(() => _badges = rows);
    }).catchError((Object _) {
      // Senza badge il profilo funziona lo stesso.
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<Map<String, dynamic>>? all = _badges;
    if (all == null) return const SizedBox.shrink();
    final List<Map<String, dynamic>> shown = widget.isOwnProfile
        ? all
        : all.where((Map<String, dynamic> b) => (b['level'] as num? ?? 0) > 0).toList();
    if (shown.isEmpty && widget.isOwnProfile) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
          color: AppColors.eleganceMidnight,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.skyBlue.withValues(alpha: 0.10)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          Row(children: <Widget>[
            Icon(Icons.military_tech_outlined, color: AppColors.skyBlue, size: 19),
            const SizedBox(width: 8),
            Expanded(
              child: Text('Badge',
                  style: TextStyle(color: AppColors.pureWhite, fontSize: 14, fontWeight: FontWeight.w600)),
            ),
            if (!widget.isOwnProfile)
              TextButton.icon(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => LaunchChallengePage(opponentId: widget.userId, opponentName: widget.userName),
                )),
                icon: const Icon(Icons.sports_kabaddi_outlined, size: 15),
                label: const Text('Sfida'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.materialSky,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                ),
              ),
          ]),
          if (shown.isNotEmpty) ...<Widget>[
            const SizedBox(height: 14),
            GameBadgeGrid(badges: shown, compact: true),
          ],
        ]),
      ),
    );
  }
}
