import 'package:flutter/material.dart';

import '../beacon/insight.dart';
import '../core/asset_paths.dart';
import 'liquid_button.dart';

/// "You appear to be offline" screen. Uses the project's dedicated
/// artwork (orientation-aware) with a Reconnect action overlaid at
/// the bottom.
///
/// Layout notes:
///   • In landscape we intentionally do NOT wrap in SafeArea so that
///     side notch insets never push the horizontally-centered button
///     off-center. The Positioned rail (left: 0, right: 0) + Center
///     handles the layout correctly regardless of cutouts.
///   • The retry button rebuilds whatever screen the caller passes
///     in — the caller decides whether that's the entry pilot, the
///     content page, or the game.
class NoSignalPage extends StatefulWidget {
  const NoSignalPage({super.key, required this.rebuildOnRetry});

  final WidgetBuilder rebuildOnRetry;

  @override
  State<NoSignalPage> createState() => _NoSignalPageState();
}

class _NoSignalPageState extends State<NoSignalPage> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    Insight.screen('offline');
  }

  Future<void> _tryAgain() async {
    if (_busy) return;
    Insight.event('offline_retry');
    setState(() => _busy = true);
    await Future<void>.delayed(const Duration(milliseconds: 550));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: widget.rebuildOnRetry),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    final bool landscape = mq.orientation == Orientation.landscape;
    final Size size = mq.size;
    final String bg = landscape
        ? AssetPaths.nowifiHorizontal
        : AssetPaths.nowifiVertical;

    return Scaffold(
      backgroundColor: const Color(0xFF0B2C5A),
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(
            bg,
            fit: BoxFit.cover,
            width: size.width,
            height: size.height,
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.center,
                end: Alignment.bottomCenter,
                colors: <Color>[Colors.transparent, Color(0xB3000000)],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: landscape ? size.height * 0.09 : size.height * 0.085,
            child: Center(
              child: SizedBox(
                width: landscape ? size.width * 0.36 : size.width * 0.62,
                child: _busy
                    ? const _RetrySpinner()
                    : LiquidButton(
                        label: 'Reconnect',
                        icon: Icons.refresh_rounded,
                        onTap: _tryAgain,
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RetrySpinner extends StatelessWidget {
  const _RetrySpinner();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: SizedBox(
        width: 36,
        height: 36,
        child: CircularProgressIndicator(
          strokeWidth: 3,
          valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFFC94A)),
        ),
      ),
    );
  }
}
