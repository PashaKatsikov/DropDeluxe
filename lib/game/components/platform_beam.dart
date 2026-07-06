import 'package:flame/components.dart';
import 'package:flame_forge2d/flame_forge2d.dart';

import '../drop_deluxe_game.dart';

/// The long seesaw beam that all the balls are stacked onto. It is a single
/// dynamic body connected to the static [PivotStand] through a revolute
/// joint created by `DropDeluxeWorld`, which is what lets it tilt.
class PlatformBeam extends BodyComponent<DropDeluxeGame> {
  PlatformBeam({
    required Vector2 position,
    required this.length,
    required Sprite sprite,
  }) : super(
         renderBody: false,
         bodyDef: BodyDef()
           ..position = position
           ..type = BodyType.dynamic
           ..angularDamping = 1.35
           ..linearDamping = 0.4,
         fixtureDefs: [
           FixtureDef(
             PolygonShape()..setAsBoxXY(length / 2, thickness / 2),
             density: 3.2,
             friction: 0.9,
             restitution: 0.04,
           ),
         ],
         children: [
           SpriteComponent(
             sprite: sprite,
             size: Vector2(length, thickness),
             anchor: Anchor.center,
           ),
         ],
       );

  static const thickness = 0.62;
  final double length;
}
