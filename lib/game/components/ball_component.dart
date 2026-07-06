import 'package:flame/components.dart';
import 'package:flame_forge2d/flame_forge2d.dart';

import '../ball_kind.dart';
import '../drop_deluxe_game.dart';

/// A single dropped ball. Its size, mass and sprite all come from [kind].
class BallComponent extends BodyComponent<DropDeluxeGame> {
  BallComponent({
    required this.kind,
    required Vector2 position,
    required Sprite sprite,
  }) : super(
         renderBody: false,
         bodyDef: BodyDef()
           ..position = position
           ..type = BodyType.dynamic
           ..angularDamping = 0.35
           ..linearDamping = 0.02
           ..bullet = true,
         fixtureDefs: [
           FixtureDef(
             CircleShape()..radius = kind.radius,
             density: kind.density,
             friction: 0.6,
             restitution: 0.06,
           ),
         ],
         children: [
           SpriteComponent(
             sprite: sprite,
             size: Vector2.all(kind.radius * 2),
             anchor: Anchor.center,
           ),
         ],
       );

  final BallKind kind;
  double _age = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    // Clean up balls that eventually roll off the ends of the beam so the
    // physics world doesn't accumulate stale bodies forever.
    if (_age < 1.5) return;
    final rect = game.camera.visibleWorldRect;
    if (position.y > rect.bottom + 14 || position.x.abs() > rect.width * 3) {
      removeFromParent();
    }
  }
}
