import 'package:flame/components.dart';

import '../drop_deluxe_game.dart';

/// Full-bleed background image that always covers the entire visible play
/// field, regardless of the device's aspect ratio.
class GameBackground extends SpriteComponent
    with HasGameReference<DropDeluxeGame> {
  GameBackground({required super.sprite}) : super(anchor: Anchor.center);

  void _fitToScreen() {
    final rect = game.camera.visibleWorldRect;
    size = Vector2(rect.width, rect.height);
    position = Vector2(rect.center.dx, rect.center.dy);
  }

  @override
  void onMount() {
    super.onMount();
    _fitToScreen();
  }

  @override
  void update(double dt) {
    super.update(dt);
    _fitToScreen();
  }
}
