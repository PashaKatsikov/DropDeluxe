import 'package:flame/flame.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_colors.dart';
import '../core/asset_paths.dart';
import '../services/score_service.dart';
import 'home_screen.dart';

/// First screen shown on launch. Unlike the rest of the (strictly portrait)
/// game, this screen follows the device's current rotation, showing either
/// the vertical or horizontal loading artwork. A horizontal progress bar
/// fills left-to-right as assets load in the background, only reaching
/// 100% right before the app actually hands off to the main menu, at which
/// point orientation gets locked to portrait for the rest of the app.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _progressController;
  late final AnimationController _dotsController;
  ScoreService? _scoreService;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);

    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..animateTo(0.9, curve: Curves.easeOutCubic);

    _dotsController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();

    // `precacheImage` inside `_prepare` needs a `BuildContext` that has
    // already been laid out (it reads `MediaQuery` via
    // `createLocalImageConfiguration`), so we defer the kick-off until
    // right after the first frame instead of calling it straight from
    // `initState`.
    WidgetsBinding.instance.addPostFrameCallback((_) => _prepare());
  }

  Future<void> _prepare() async {
    final results = await Future.wait<Object?>([
      ScoreService.create(),
      _precacheGameAssets(),
      Future<void>.delayed(const Duration(milliseconds: 2000)),
    ]);
    _scoreService = results[0] as ScoreService;

    if (!mounted) return;
    // The bar only ever completes right here, immediately before launch.
    await _progressController.animateTo(
      1.0,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOut,
    );
    await Future<void>.delayed(const Duration(milliseconds: 220));
    if (!mounted) return;

    await SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    if (!mounted) return;

    await Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (context, animation, secondaryAnimation) =>
            HomeScreen(scoreService: _scoreService!),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  Future<void> _precacheGameAssets() async {
    await Future.wait([
      precacheImage(const AssetImage(AssetPaths.gameNameLogo), context),
      Flame.images.load(AssetPaths.flame(AssetPaths.platformBase)),
      Flame.images.load(AssetPaths.flame(AssetPaths.platformBeam)),
      Flame.images.load(AssetPaths.flame(AssetPaths.dropIndicator)),
      Flame.images.load(AssetPaths.flame(AssetPaths.ballBlue)),
      Flame.images.load(AssetPaths.flame(AssetPaths.ballTurquoise)),
      Flame.images.load(AssetPaths.flame(AssetPaths.ballOrange)),
      Flame.images.load(AssetPaths.flame(AssetPaths.ballMetallic)),
      Flame.images.load(AssetPaths.flame(AssetPaths.bg2)),
    ]);
  }

  @override
  void dispose() {
    _progressController.dispose();
    _dotsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final orientation = MediaQuery.of(context).orientation;
    final backgroundAsset = orientation == Orientation.portrait
        ? AssetPaths.loadingVertical
        : AssetPaths.loadingHorizontal;

    return Scaffold(
      backgroundColor: AppColors.skyBottom,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            backgroundAsset,
            key: ValueKey(backgroundAsset),
            fit: BoxFit.cover,
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              // Only the bottom inset matters here: on some devices the
              // left/right system insets are asymmetric in landscape (e.g.
              // a camera cutout or gesture area on one side only), and
              // letting SafeArea apply those would push this horizontally
              // centered content off-center relative to the actual screen.
              left: false,
              top: false,
              right: false,
              minimum: const EdgeInsets.only(bottom: 20),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: orientation == Orientation.portrait ? 40 : 90,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedBuilder(
                      animation: _dotsController,
                      builder: (context, _) {
                        final dotCount = (_dotsController.value * 4).floor() % 4;
                        return Text(
                          'Loading${'.' * dotCount}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                            shadows: [
                              Shadow(color: Colors.black45, blurRadius: 6),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    _LoadingBar(controller: _progressController),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadingBar extends StatelessWidget {
  const _LoadingBar({required this.controller});

  final AnimationController controller;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 14,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.35),
          border: Border.all(color: Colors.white.withValues(alpha: 0.5)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: AnimatedBuilder(
          animation: controller,
          builder: (context, _) {
            return FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: controller.value.clamp(0.0, 1.0),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: AppColors.buttonGradient,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
