import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame_forge2d/flame_forge2d.dart';

import '../core/asset_paths.dart';
import 'ball_kind.dart';
import 'components/ball_component.dart';
import 'components/drop_indicator.dart';
import 'components/game_background.dart';
import 'components/pivot_stand.dart';
import 'components/platform_beam.dart';
import 'drop_deluxe_game.dart';

/// Holds and drives the actual "balance the seesaw" simulation: the beam,
/// its pivot, the incoming balls, the aim indicator, difficulty scaling and
/// the game-over/tilt detection. All Forge2D bodies must live directly on
/// this world (never nested inside other components) per Forge2D rules.
class DropDeluxeWorld extends Forge2DWorld
    with DragCallbacks, HasGameReference<DropDeluxeGame> {
  /// Beam tips over and the run ends once |angle| exceeds this, in radians
  /// (~32 degrees, matches the "falls past the allowed tilt" rule).
  static const double maxTiltAngle = 0.56;

  /// Below this angle a placement counts as "clean" for the safety streak.
  static const double dangerAngle = 0.32;

  final Random _random = Random();

  late final Map<BallKind, Sprite> _ballSprites;
  late final Sprite _beamSprite;
  late final Sprite _baseSprite;
  late final Sprite _indicatorSprite;
  late final Sprite _bgSprite;

  late PlatformBeam _beam;
  late PivotStand _pivot;
  late DropIndicator _indicator;

  double _pivotY = 0;
  double _spawnY = 0;
  double _minX = 0;
  double _maxX = 0;

  bool _aiming = false;
  bool _busy = false;
  double _cooldown = 0;
  bool _gameOverTriggered = false;
  BallKind _pendingKind = BallKind.small;
  BallKind _kindInFlight = BallKind.small;

  @override
  Future<void> onLoad() async {
    super.onLoad();
    await _loadSprites();
    await _buildScene();
  }

  Future<void> _loadSprites() async {
    final images = game.images;
    final results = await Future.wait([
      images.load(AssetPaths.flame(AssetPaths.bg2)),
      images.load(AssetPaths.flame(AssetPaths.platformBase)),
      images.load(AssetPaths.flame(AssetPaths.platformBeam)),
      images.load(AssetPaths.flame(AssetPaths.dropIndicator)),
      images.load(AssetPaths.flame(AssetPaths.ballBlue)),
      images.load(AssetPaths.flame(AssetPaths.ballTurquoise)),
      images.load(AssetPaths.flame(AssetPaths.ballOrange)),
      images.load(AssetPaths.flame(AssetPaths.ballMetallic)),
    ]);
    _bgSprite = Sprite(results[0]);
    _baseSprite = Sprite(results[1]);
    _beamSprite = Sprite(results[2]);
    _indicatorSprite = Sprite(results[3]);
    _ballSprites = {
      BallKind.small: Sprite(results[4]),
      BallKind.medium: Sprite(results[5]),
      BallKind.large: Sprite(results[6]),
      BallKind.heavy: Sprite(results[7]),
    };
  }

  Future<void> _buildScene() async {
    final rect = game.camera.visibleWorldRect;

    add(GameBackground(sprite: _bgSprite));

    _pivotY = rect.top + rect.height * 0.58;
    final beamLength = DropDeluxeGame.worldWidth * 0.74;
    final baseAspect = _baseSprite.srcSize.y / _baseSprite.srcSize.x;
    final baseWidth = beamLength * 0.26;

    _pivot = PivotStand(
      position: Vector2(0, _pivotY),
      visualWidth: baseWidth,
      visualHeight: baseWidth * baseAspect,
      sprite: _baseSprite,
    );
    add(_pivot);

    _beam = PlatformBeam(
      position: Vector2(0, _pivotY - PlatformBeam.thickness / 2),
      length: beamLength,
      sprite: _beamSprite,
    );
    add(_beam);

    await Future.wait([_pivot.loaded, _beam.loaded]);

    final jointDef = RevoluteJointDef()
      ..initialize(_pivot.body, _beam.body, Vector2(0, _pivotY));
    createJoint(RevoluteJoint(jointDef));

    _spawnY = rect.top + rect.height * 0.14;
    const edgeMargin = 1.6;
    _minX = -beamLength / 2 + edgeMargin;
    _maxX = beamLength / 2 - edgeMargin;

    final markerAspect = _indicatorSprite.srcSize.y / _indicatorSprite.srcSize.x;
    _indicator = DropIndicator(
      markerSprite: _indicatorSprite,
      markerAspect: markerAspect,
    )..position = Vector2(0, _spawnY);
    add(_indicator);

    _queueNextBall();
  }

  void _queueNextBall() {
    _pendingKind = BallKind.randomForProgress(game.ballsPlaced.value, _random);
    _indicator.showKind(_pendingKind, _ballSprites[_pendingKind]!);
  }

  void _moveIndicator(double worldX) {
    _indicator.position.x = worldX.clamp(_minX, _maxX);
  }

  bool get _inputLocked =>
      game.isGameOver.value || game.isPausedByUser.value || _busy;

  @override
  void onDragStart(DragStartEvent event) {
    super.onDragStart(event);
    if (_inputLocked) return;
    _aiming = true;
    _moveIndicator(event.localPosition.x);
  }

  @override
  void onDragUpdate(DragUpdateEvent event) {
    super.onDragUpdate(event);
    if (!_aiming) return;
    _moveIndicator(event.localEndPosition.x);
  }

  @override
  void onDragEnd(DragEndEvent event) {
    super.onDragEnd(event);
    if (!_aiming) return;
    _aiming = false;
    _dropBall();
  }

  // Deliberately does not call super: the default `DragCallbacks`
  // implementation forwards cancellation into `onDragEnd`, which would drop
  // a ball involuntarily. A cancelled gesture should just stop aiming.
  @override
  // ignore: must_call_super
  void onDragCancel(DragCancelEvent event) {
    _aiming = false;
  }

  void _dropBall() {
    if (_busy || game.isGameOver.value || game.isPausedByUser.value) return;
    _kindInFlight = _pendingKind;
    final position = Vector2(_indicator.position.x, _spawnY);
    add(
      BallComponent(
        kind: _kindInFlight,
        position: position,
        sprite: _ballSprites[_kindInFlight]!,
      ),
    );
    game.registerBallPlaced();
    _busy = true;
    _cooldown = 1.0;
  }

  static const _kindBonus = {
    BallKind.small: 0,
    BallKind.medium: 3,
    BallKind.large: 6,
    BallKind.heavy: 9,
  };

  @override
  void update(double dt) {
    super.update(dt);
    if (game.isGameOver.value || game.isPausedByUser.value) return;

    final angle = _beam.body.angle;
    if (angle.abs() > maxTiltAngle) {
      _handleGameOver();
      return;
    }

    if (_busy) {
      _cooldown -= dt;
      if (_cooldown <= 0) {
        _busy = false;
        final safe = angle.abs() < dangerAngle;
        game.registerStreak(safe);
        game.addScore((10 + (_kindBonus[_kindInFlight] ?? 0)).toDouble());
        _queueNextBall();
      }
    }
  }

  void _handleGameOver() {
    if (_gameOverTriggered) return;
    _gameOverTriggered = true;
    game.triggerGameOver();
  }

  /// Wipes the play field back to a fresh starting state for a new run.
  void resetGame() {
    _gameOverTriggered = false;
    _aiming = false;
    _busy = false;
    _cooldown = 0;

    for (final ball in children.whereType<BallComponent>().toList()) {
      ball.removeFromParent();
    }

    _beam.body
      ..setTransform(Vector2(0, _pivotY - PlatformBeam.thickness / 2), 0)
      ..linearVelocity = Vector2.zero()
      ..angularVelocity = 0
      ..setAwake(true);

    _moveIndicator(0);
    _queueNextBall();
  }
}
