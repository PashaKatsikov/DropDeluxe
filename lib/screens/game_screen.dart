import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../game/drop_deluxe_game.dart';
import '../game/overlays/game_over_overlay.dart';
import '../game/overlays/hud_overlay.dart';
import '../game/overlays/pause_overlay.dart';
import '../services/score_service.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.scoreService});

  final ScoreService scoreService;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final DropDeluxeGame _game;

  @override
  void initState() {
    super.initState();
    _game = DropDeluxeGame(
      bestScoreAtStart: widget.scoreService.bestScore,
      bestBallsAtStart: widget.scoreService.bestBalls,
    );
  }

  void _goHome() {
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_game.isGameOver.value) {
          _goHome();
        } else {
          _game.togglePause();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            Positioned.fill(
              child: GameWidget<DropDeluxeGame>(
                game: _game,
                overlayBuilderMap: {
                  'gameOver': (context, game) => GameOverOverlay(
                        game: game,
                        scoreService: widget.scoreService,
                        onRestart: game.restart,
                        onHome: _goHome,
                      ),
                  'paused': (context, game) => PauseOverlay(
                        onResume: game.togglePause,
                        onHome: _goHome,
                      ),
                },
              ),
            ),
            // Plain, non-interactive stat chips sit on top of the game
            // canvas, but only the pause button (a real InkWell) actually
            // absorbs touches, so drag gestures for aiming still reach the
            // game underneath everywhere else on the HUD.
            Positioned.fill(
              child: HudOverlay(game: _game, onPause: _game.togglePause),
            ),
          ],
        ),
      ),
    );
  }
}
