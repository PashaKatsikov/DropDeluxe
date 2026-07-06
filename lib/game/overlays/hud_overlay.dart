import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../drop_deluxe_game.dart';

/// Always-on top panel showing the five counters called out in the design
/// doc: current score, best score, balls placed this run, elapsed time and
/// the all-time best ball count, plus a pause button.
class HudOverlay extends StatelessWidget {
  const HudOverlay({super.key, required this.game, required this.onPause});

  final DropDeluxeGame game;
  final VoidCallback onPause;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ValueListenableBuilder<int>(
                        valueListenable: game.score,
                        builder: (context, value, _) => _StatChip(
                          icon: Icons.star_rounded,
                          label: 'Score',
                          value: '$value',
                          large: true,
                        ),
                      ),
                      const SizedBox(height: 6),
                      _StatChip(
                        icon: Icons.emoji_events_rounded,
                        label: 'Best',
                        value: '${game.bestScoreAtStart}',
                      ),
                    ],
                  ),
                ),
                _PauseButton(onTap: onPause),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                ValueListenableBuilder<int>(
                  valueListenable: game.ballsPlaced,
                  builder: (context, value, _) => _StatChip(
                    icon: Icons.circle,
                    label: 'Balls',
                    value: '$value',
                  ),
                ),
                ValueListenableBuilder<int>(
                  valueListenable: game.elapsedSeconds,
                  builder: (context, value, _) => _StatChip(
                    icon: Icons.timer_rounded,
                    label: 'Time',
                    value: _formatTime(value),
                  ),
                ),
                _StatChip(
                  icon: Icons.military_tech_rounded,
                  label: 'Max balls',
                  value: '${game.bestBallsAtStart}',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatTime(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.icon,
    required this.label,
    required this.value,
    this.large = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool large;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.panelDarkTranslucent,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: AppColors.accentGold, size: large ? 18 : 14),
          const SizedBox(width: 5),
          Text(
            value,
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: large ? 20 : 13,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontWeight: FontWeight.w600,
              fontSize: large ? 12 : 10,
            ),
          ),
        ],
      ),
    );
  }
}

class _PauseButton extends StatelessWidget {
  const _PauseButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.panelDarkTranslucent,
      shape: const CircleBorder(
        side: BorderSide(color: Colors.white24),
      ),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: const Padding(
          padding: EdgeInsets.all(10),
          child: Icon(Icons.pause_rounded, color: Colors.white, size: 22),
        ),
      ),
    );
  }
}
