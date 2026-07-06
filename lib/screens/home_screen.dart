import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/asset_paths.dart';
import '../services/score_service.dart';
import 'game_screen.dart';
import 'webview_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.scoreService});

  final ScoreService scoreService;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _privacyUrl = 'https://dropdelluxe.com/privacy-policy.html';
  static const _supportUrl = 'https://dropdelluxe.com/support.html';

  Future<void> _play() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GameScreen(scoreService: widget.scoreService),
      ),
    );
    setState(() {});
  }

  void _openWebView(String title, String url) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => WebViewScreen(title: title, url: url),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final service = widget.scoreService;
    final challenge = service.todayChallenge;
    final progress = service.challengeProgress;
    final completed = service.challengeCompleted;
    final progressRatio = (progress / challenge.target).clamp(0.0, 1.0);

    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: constraints.maxHeight),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Hero(
                              tag: 'game-logo',
                              child: Image.asset(
                                AssetPaths.gameNameLogo,
                                width: 260,
                              ),
                            ),
                            const SizedBox(height: 28),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _MiniStat(
                                  icon: Icons.emoji_events_rounded,
                                  label: 'Best Score',
                                  value: '${service.bestScore}',
                                ),
                                const SizedBox(width: 14),
                                _MiniStat(
                                  icon: Icons.circle,
                                  label: 'Best Balls',
                                  value: '${service.bestBalls}',
                                ),
                              ],
                            ),
                            const SizedBox(height: 26),
                            _PlayButton(onTap: _play),
                            const SizedBox(height: 22),
                            _DailyChallengeCard(
                              challenge: challenge,
                              progress: progress,
                              ratio: progressRatio,
                              completed: completed,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              // Kept outside the scrollable area so these links are always
              // fully visible at the bottom, never requiring a scroll.
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _TextLinkButton(
                      label: 'Privacy Policy',
                      onTap: () => _openWebView('Privacy Policy', _privacyUrl),
                    ),
                    Container(
                      width: 1,
                      height: 14,
                      color: Colors.white38,
                      margin: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    _TextLinkButton(
                      label: 'Support',
                      onTap: () => _openWebView('Support', _supportUrl),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(30);
    return Container(
      width: 220,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: const [
          BoxShadow(
            color: Colors.black38,
            blurRadius: 16,
            offset: Offset(0, 8),
          ),
        ],
      ),
      // The shadow lives on this outer, unclipped box; the gradient fill and
      // the ink ripple live inside a ClipRRect so InkWell's hover/press
      // overlay can never bleed past the rounded corners as translucent
      // "wings".
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Ink(
              padding: const EdgeInsets.symmetric(vertical: 18),
              decoration: const BoxDecoration(gradient: AppColors.buttonGradient),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.play_arrow_rounded, color: AppColors.deepBlue, size: 30),
                  SizedBox(width: 6),
                  Text(
                    'PLAY',
                    style: TextStyle(
                      color: AppColors.deepBlue,
                      fontWeight: FontWeight.w900,
                      fontSize: 22,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 140,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      decoration: BoxDecoration(
        color: AppColors.panelDarkTranslucent,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppColors.accentGold, size: 22),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 18,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _DailyChallengeCard extends StatelessWidget {
  const _DailyChallengeCard({
    required this.challenge,
    required this.progress,
    required this.ratio,
    required this.completed,
  });

  final DailyChallenge challenge;
  final int progress;
  final double ratio;
  final bool completed;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.panelDarkTranslucent,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                completed ? Icons.check_circle_rounded : Icons.flag_rounded,
                color: completed ? AppColors.success : AppColors.accentGold,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                'Daily Challenge · ${challenge.title}',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            challenge.description,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 12.5),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              backgroundColor: Colors.white24,
              valueColor: AlwaysStoppedAnimation(
                completed ? AppColors.success : AppColors.accentGold,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              completed ? 'Completed!' : '$progress / ${challenge.target}',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TextLinkButton extends StatelessWidget {
  const _TextLinkButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.85),
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            decoration: TextDecoration.underline,
            decorationColor: Colors.white54,
          ),
        ),
      ),
    );
  }
}
