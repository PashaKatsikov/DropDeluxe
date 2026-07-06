import 'package:flame_forge2d/flame_forge2d.dart';
import 'package:flutter/foundation.dart' hide Category;
import 'package:flutter/material.dart' show Color;

import 'drop_deluxe_world.dart';

/// The root Flame game object. It mostly just wires up the physics world,
/// the camera zoom (so the fixed-width play field always fills the screen
/// edge-to-edge regardless of device aspect ratio) and the small bag of
/// reactive stats that the Flutter HUD/overlays observe.
class DropDeluxeGame extends Forge2DGame<DropDeluxeWorld> {
  DropDeluxeGame({required this.bestScoreAtStart, required this.bestBallsAtStart})
    : super(gravity: Vector2(0, 24), world: DropDeluxeWorld());

  /// Width of the play field in Forge2D world units. Kept constant so the
  /// relative scale of the platform and balls never changes between
  /// devices, matching the "field size stays the same" rule from the game
  /// design document.
  static const double worldWidth = 20;

  final int bestScoreAtStart;
  final int bestBallsAtStart;

  final ValueNotifier<int> score = ValueNotifier<int>(0);
  final ValueNotifier<int> ballsPlaced = ValueNotifier<int>(0);
  final ValueNotifier<int> elapsedSeconds = ValueNotifier<int>(0);
  final ValueNotifier<int> streak = ValueNotifier<int>(0);
  final ValueNotifier<bool> isGameOver = ValueNotifier<bool>(false);
  final ValueNotifier<bool> isPausedByUser = ValueNotifier<bool>(false);

  double _scoreAccumulator = 0;
  double _elapsedAccumulator = 0;

  void addScore(double amount) {
    _scoreAccumulator += amount;
    final whole = _scoreAccumulator.floor();
    if (whole > 0) {
      _scoreAccumulator -= whole;
      score.value += whole;
    }
  }

  void registerBallPlaced() => ballsPlaced.value += 1;

  void registerStreak(bool safe) {
    streak.value = safe ? streak.value + 1 : 0;
    if (safe && streak.value % 5 == 0) {
      addScore(50);
    }
  }

  bool _gameOverHandled = false;

  void triggerGameOver() {
    if (isGameOver.value) return;
    isGameOver.value = true;
    _gameOverHandled = false;
    pauseEngine();
    overlays.add('gameOver');
  }

  /// Runs [onHandled] exactly once, right after game over triggers, useful
  /// for persisting the final score without re-triggering on rebuilds.
  void consumeGameOverOnce(void Function() onHandled) {
    if (_gameOverHandled) return;
    _gameOverHandled = true;
    onHandled();
  }

  void togglePause() {
    if (isGameOver.value) return;
    if (isPausedByUser.value) {
      isPausedByUser.value = false;
      overlays.remove('paused');
      resumeEngine();
    } else {
      isPausedByUser.value = true;
      overlays.add('paused');
      pauseEngine();
    }
  }

  void restart() {
    overlays.remove('gameOver');
    overlays.remove('paused');
    isGameOver.value = false;
    isPausedByUser.value = false;
    score.value = 0;
    ballsPlaced.value = 0;
    elapsedSeconds.value = 0;
    streak.value = 0;
    _scoreAccumulator = 0;
    _elapsedAccumulator = 0;
    world.resetGame();
    resumeEngine();
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    camera.viewfinder.zoom = size.x / worldWidth;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (isGameOver.value || isPausedByUser.value) return;
    addScore(dt * 1.6);
    _elapsedAccumulator += dt;
    if (_elapsedAccumulator >= 1.0) {
      _elapsedAccumulator -= 1.0;
      elapsedSeconds.value += 1;
    }
  }

  @override
  Color backgroundColor() => const Color(0xFF57C3F2);
}
