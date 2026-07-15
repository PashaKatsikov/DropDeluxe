import 'package:flutter/material.dart';

import '../beacon/insight.dart';
import '../beacon/pulse_probe.dart';
import '../beacon/registry.dart';
import '../beacon/signal_hub.dart';
import '../core/asset_paths.dart';
import '../keep/setup_deck.dart';
import 'canvas_page.dart';
import 'liquid_button.dart';

/// Push opt-in promo shown once before the WebView (gray path).
/// The two actions:
///   * Accept → OS permission dialog, then continue to the WebView.
///   * Skip   → 3-day cooldown per TZ, then continue to the WebView.
///
/// Layout invariants (see gray_part_pitfalls §12, §14, §18):
///   * Both actions are REAL gradient buttons — Skip is not a text
///     link. Height ≥ 44 dp.
///   * In landscape we DO NOT use SafeArea so side notch insets
///     never push the row off horizontal center; buttons live inside
///     a Positioned(left:0, right:0) rail with Center + Row.
class NotifPromptPage extends StatefulWidget {
  const NotifPromptPage({
    super.key,
    required this.registry,
    required this.signalHub,
    required this.pulse,
    required this.contentUrl,
  });

  final Registry registry;
  final SignalHub signalHub;
  final PulseProbe pulse;
  final String contentUrl;

  @override
  State<NotifPromptPage> createState() => _NotifPromptPageState();
}

class _NotifPromptPageState extends State<NotifPromptPage> {
  @override
  void initState() {
    super.initState();
    Insight.screen('push_invite');
  }

  Future<void> _accept(BuildContext ctx) async {
    Insight.event('push_invite_accept');
    final bool granted = await widget.signalHub.askPermission();
    Insight.tag('notif_permission', granted ? 'granted' : 'denied');
    Insight.event(granted ? 'push_granted' : 'push_denied');
    if (!granted) {
      await widget.registry.setInviteQuietUntil(_cooldownAnchor());
    }
    if (ctx.mounted) _forward(ctx);
  }

  Future<void> _skip(BuildContext ctx) async {
    Insight.event('push_invite_skip');
    Insight.tag('notif_permission', 'skipped');
    await widget.registry.setInviteQuietUntil(_cooldownAnchor());
    if (ctx.mounted) _forward(ctx);
  }

  int _cooldownAnchor() =>
      DateTime.now().millisecondsSinceEpoch ~/ 1000 +
      SetupDeck.inviteQuietPeriodSeconds;

  void _forward(BuildContext ctx) {
    Navigator.of(ctx).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => CanvasPage(
          url: widget.contentUrl,
          registry: widget.registry,
          signalHub: widget.signalHub,
          pulse: widget.pulse,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    final bool landscape = mq.orientation == Orientation.landscape;
    final Size size = mq.size;
    final String bg = landscape
        ? AssetPaths.notificationsHorizontal
        : AssetPaths.notificationsVertical;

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
                colors: <Color>[Colors.transparent, Color(0x99000000)],
              ),
            ),
          ),
          if (landscape)
            _LandscapeActions(
              size: size,
              onAccept: () => _accept(context),
              onSkip: () => _skip(context),
            )
          else
            _PortraitActions(
              size: size,
              onAccept: () => _accept(context),
              onSkip: () => _skip(context),
            ),
        ],
      ),
    );
  }
}

class _PortraitActions extends StatelessWidget {
  const _PortraitActions({
    required this.size,
    required this.onAccept,
    required this.onSkip,
  });

  final Size size;
  final VoidCallback onAccept;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: size.height * 0.08,
      child: SafeArea(
        top: false,
        left: false,
        right: false,
        minimum: const EdgeInsets.only(bottom: 8),
        child: Center(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: size.width * 0.09),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                LiquidButton(
                  label: 'Accept',
                  icon: Icons.notifications_active_rounded,
                  minWidth: size.width * 0.66,
                  onTap: onAccept,
                ),
                const SizedBox(height: 14),
                LiquidButton(
                  label: 'Skip',
                  tone: LiquidTone.glass,
                  dense: true,
                  minWidth: size.width * 0.44,
                  onTap: onSkip,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LandscapeActions extends StatelessWidget {
  const _LandscapeActions({
    required this.size,
    required this.onAccept,
    required this.onSkip,
  });

  final Size size;
  final VoidCallback onAccept;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    // No SafeArea in landscape — the row is centered from the raw
    // screen edges so a camera cutout on one side never nudges the
    // horizontal center of the button pair.
    return Positioned(
      left: 0,
      right: 0,
      bottom: size.height * 0.07,
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            LiquidButton(
              label: 'Accept',
              icon: Icons.notifications_active_rounded,
              dense: true,
              minWidth: size.width * 0.22,
              onTap: onAccept,
            ),
            const SizedBox(width: 24),
            LiquidButton(
              label: 'Skip',
              tone: LiquidTone.glass,
              dense: true,
              minWidth: size.width * 0.22,
              onTap: onSkip,
            ),
          ],
        ),
      ),
    );
  }
}
