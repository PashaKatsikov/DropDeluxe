import 'dart:math';

import 'package:dropdeluxgame/core/asset_paths.dart';

/// The four ball archetypes described in the game design doc, each with its
/// own visual, radius (in Forge2D world units) and density (mass per unit
/// area) so that bigger/denser balls genuinely tip the platform harder.
enum BallKind {
  small(
    asset: AssetPaths.ballBlue,
    radius: 0.72,
    density: 1.0,
    label: 'Small',
  ),
  medium(
    asset: AssetPaths.ballTurquoise,
    radius: 0.98,
    density: 1.25,
    label: 'Medium',
  ),
  large(
    asset: AssetPaths.ballOrange,
    radius: 1.28,
    density: 1.5,
    label: 'Large',
  ),
  heavy(
    asset: AssetPaths.ballMetallic,
    radius: 0.88,
    density: 3.4,
    label: 'Heavy',
  );

  const BallKind({
    required this.asset,
    required this.radius,
    required this.density,
    required this.label,
  });

  final String asset;
  final double radius;
  final double density;
  final String label;

  double get mass => radius * radius * pi * density;

  /// Weighted random pick whose weights shift towards bigger/heavier balls
  /// as [ballsPlaced] grows, so the game gets progressively harder while
  /// the core mechanic stays exactly the same (per the design doc).
  static BallKind randomForProgress(int ballsPlaced, Random random) {
    final List<(BallKind, double)> weights;
    if (ballsPlaced < 8) {
      weights = const [
        (BallKind.small, 70),
        (BallKind.medium, 25),
        (BallKind.large, 5),
        (BallKind.heavy, 0),
      ];
    } else if (ballsPlaced < 20) {
      weights = const [
        (BallKind.small, 48),
        (BallKind.medium, 32),
        (BallKind.large, 14),
        (BallKind.heavy, 6),
      ];
    } else if (ballsPlaced < 40) {
      weights = const [
        (BallKind.small, 32),
        (BallKind.medium, 30),
        (BallKind.large, 22),
        (BallKind.heavy, 16),
      ];
    } else {
      weights = const [
        (BallKind.small, 24),
        (BallKind.medium, 24),
        (BallKind.large, 26),
        (BallKind.heavy, 26),
      ];
    }

    final total = weights.fold<double>(0, (sum, e) => sum + e.$2);
    var roll = random.nextDouble() * total;
    for (final entry in weights) {
      if (roll < entry.$2) return entry.$1;
      roll -= entry.$2;
    }
    return weights.last.$1;
  }
}
