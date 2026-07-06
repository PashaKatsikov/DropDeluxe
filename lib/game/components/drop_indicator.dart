import 'dart:math';

import 'package:flame/components.dart';

import '../ball_kind.dart';

/// Floating aim helper shown above the spawn line while the player is
/// choosing where to drop the next ball: the upcoming ball's own sprite on
/// top, and the arrow/marker graphic underneath pointing straight down at
/// the chosen column.
class DropIndicator extends PositionComponent {
  DropIndicator({required Sprite markerSprite, required double markerAspect})
    : super(anchor: Anchor.topCenter) {
    _marker = SpriteComponent(
      sprite: markerSprite,
      size: Vector2(1.7, 1.7 * markerAspect),
      anchor: Anchor.topCenter,
    );
    _ballPreview = SpriteComponent(anchor: Anchor.bottomCenter);
    addAll([_marker, _ballPreview]);
  }

  late final SpriteComponent _marker;
  late final SpriteComponent _ballPreview;

  void showKind(BallKind kind, Sprite sprite) {
    final diameter = kind.radius * 2;
    _ballPreview
      ..sprite = sprite
      ..size = Vector2.all(diameter)
      ..position = Vector2(0, -0.35);
  }

  double _bobTime = 0;
  @override
  void update(double dt) {
    super.update(dt);
    _bobTime += dt;
    _ballPreview.position.y = -0.35 + 0.12 * sin(_bobTime * 3.2);
  }
}
