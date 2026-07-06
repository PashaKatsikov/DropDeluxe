import 'package:flame/components.dart';
import 'package:flame_forge2d/flame_forge2d.dart';

import '../drop_deluxe_game.dart';

/// The static central support the [PlatformBeam] balances on. It carries no
/// fixtures of its own; it only exists to give the revolute joint a fixed
/// anchor point to pivot around, and to draw the pedestal graphic.
class PivotStand extends BodyComponent<DropDeluxeGame> {
  PivotStand({
    required Vector2 position,
    required this.visualWidth,
    required this.visualHeight,
    required Sprite sprite,
  }) : super(
         renderBody: false,
         bodyDef: BodyDef()
           ..position = position
           ..type = BodyType.static,
         children: [
           SpriteComponent(
             sprite: sprite,
             size: Vector2(visualWidth, visualHeight),
             anchor: Anchor.topCenter,
           ),
         ],
       );

  final double visualWidth;
  final double visualHeight;
}
