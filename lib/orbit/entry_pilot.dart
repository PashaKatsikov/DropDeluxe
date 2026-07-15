import 'dart:io';

import 'package:flame/flame.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../beacon/insight.dart';
import '../beacon/pulse_probe.dart';
import '../beacon/portal_relay.dart';
import '../beacon/registry.dart';
import '../beacon/signal_hub.dart';
import '../beacon/track_sync.dart';
import '../contract/pilot_answer.dart';
import '../contract/route_kind.dart';
import '../core/app_colors.dart';
import '../core/asset_paths.dart';
import '../panel/canvas_page.dart';
import '../panel/no_signal_page.dart';
import '../panel/notif_prompt.dart';
import '../screens/home_screen.dart';
import '../services/score_service.dart';

// ╔═══════════════════════════════════════════════════════════════╗
// ║  entry_pilot — loading splash + gray/game routing decision    ║
// ╚═══════════════════════════════════════════════════════════════╝
// Single startup screen for the whole app. Shows the loading
// artwork + progress bar while resolving connectivity, attribution
// and the config endpoint verdict.
//
// State machine (mirrors the RouteKind values in the registry):
//   • blank    → first launch. Offline? → NoSignalPage on frame 1.
//                Online? → attribution → config → gamePath / webPath
//                and stamp the choice permanently.
//   • gamePath → game screen (no network calls, launches offline OK).
//   • webPath  → resume the cached URL, refresh in background,
//                or show NoSignalPage if there is nothing to open.
//
// [FIRST-LAUNCH UX] If the FIRST launch is offline, we jump to the
// no-signal screen on frame 1 — never a splash flicker, never the
// system launch background. Retry restarts the whole pipeline.

class EntryPilot extends StatefulWidget {
  const EntryPilot({
    super.key,
    required this.registry,
    required this.pulse,
    required this.tracker,
    required this.relay,
    required this.signalHub,
  });

  final Registry registry;
  final PulseProbe pulse;
  final TrackSync tracker;
  final PortalRelay relay;
  final SignalHub signalHub;

  @override
  State<EntryPilot> createState() => _EntryPilotState();
}

class _EntryPilotState extends State<EntryPilot>
    with SingleTickerProviderStateMixin {
  double _bar = 0.06;
  bool _routed = false;
  late final AnimationController _dots;

  @override
  void initState() {
    super.initState();
    _dots = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    )..repeat();
    widget.signalHub.onTokenChurn = _onTokenChurn;
    Insight.screen('loading');
    _drive();
  }

  @override
  void dispose() {
    widget.signalHub.onTokenChurn = null;
    _dots.dispose();
    super.dispose();
  }

  void _lift(double v) {
    if (mounted) setState(() => _bar = v);
  }

  Future<void> _drive() async {
    await widget.signalHub.boot();
    _lift(0.2);

    switch (widget.registry.currentRoute()) {
      case RouteKind.gamePath:
        // Returning game user: launch the game with no network.
        await _routeToGame(initialLift: 0.4);
        break;
      case RouteKind.webPath:
        await _resumeWeb();
        break;
      case RouteKind.blank:
        await _firstRun();
        break;
    }
  }

  Future<void> _firstRun() async {
    if (!await widget.pulse.hasReach()) {
      _lift(1.0);
      await _tinyPause();
      Insight.event('route_offline');
      _routeToOffline();
      return;
    }
    _lift(0.35);

    await widget.tracker.kick();
    await Future.wait<void>(<Future<void>>[
      widget.tracker.waitInstall(),
      widget.tracker.waitDeepLink(),
    ]);
    _lift(0.7);

    final PilotAnswer answer = await _askPortal();
    if (answer.greenLight && answer.hasDestination) {
      await widget.registry.stampRoute(RouteKind.webPath);
      _lift(1.0);
      await _tinyPause();
      Insight.tag('run_mode', 'web');
      Insight.event('route_web');
      _routeToWeb(answer.destination!);
    } else {
      await widget.registry.stampRoute(RouteKind.gamePath);
      Insight.tag('run_mode', 'native');
      Insight.event('route_native');
      await _routeToGame(initialLift: 0.85);
    }
  }

  Future<void> _resumeWeb() async {
    if (!await widget.pulse.hasReach()) {
      _lift(1.0);
      Insight.event('route_offline');
      _routeToOffline();
      return;
    }
    _lift(0.35);

    // A pending cold-tap push URL wins over everything else.
    final String? pushed = await widget.registry.claimColdPushUrl();
    if (pushed != null) {
      _lift(1.0);
      await _tinyPause();
      Insight.tag('run_mode', 'web');
      Insight.event('route_push_link');
      _routeToWeb(pushed);
      return;
    }

    final String? cached = await widget.registry.readSavedUrl();

    await widget.tracker.kick();
    await Future.wait<void>(<Future<void>>[
      widget.tracker.waitInstall(seconds: 10),
      widget.tracker.waitDeepLink(),
    ]);
    _lift(0.7);

    final PilotAnswer answer = await _askPortal();
    _lift(1.0);
    await _tinyPause();

    if (answer.greenLight && answer.hasDestination) {
      Insight.tag('run_mode', 'web');
      Insight.event('route_web');
      _routeToWeb(answer.destination!);
    } else if (cached != null && cached.isNotEmpty) {
      Insight.tag('run_mode', 'web');
      Insight.event('route_cached_link');
      _routeToWeb(cached);
    } else {
      Insight.event('route_offline');
      _routeToOffline();
    }
  }

  Future<PilotAnswer> _askPortal() async {
    final String locale = Platform.localeName.replaceAll('-', '_');
    final Map<String, dynamic> body =
        await widget.tracker.composeConfigBody(
      locale: locale,
      pushToken: widget.signalHub.token,
    );
    // Identify the session by AppsFlyer id once attribution is resolved.
    Insight.identify(
      body['af_id']?.toString(),
      tags: <String, String>{
        'af_status': body['af_status']?.toString() ?? '',
        'media_source': body['media_source']?.toString() ?? '',
        'campaign': body['campaign']?.toString() ?? '',
        'os': body['os']?.toString() ?? '',
        'locale': body['locale']?.toString() ?? '',
      },
    );
    return widget.relay.query(body);
  }

  void _onTokenChurn(String token) async {
    // FCM rotated the token — resend the config so future pushes
    // reach this install.
    final String locale = Platform.localeName.replaceAll('-', '_');
    final Map<String, dynamic> body =
        await widget.tracker.composeConfigBody(
      locale: locale,
      pushToken: token,
    );
    widget.relay.query(body);
  }

  Future<void> _tinyPause() =>
      Future<void>.delayed(const Duration(milliseconds: 320));

  // ─── Routing ───

  Future<void> _routeToGame({required double initialLift}) async {
    _lift(initialLift);
    // The white experience is portrait-locked.
    await SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    final ScoreService svc = await ScoreService.create();
    await _warmFlameArt();
    _lift(1.0);
    await _tinyPause();
    if (_routed || !mounted) return;
    _routed = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => HomeScreen(scoreService: svc),
      ),
    );
  }

  Future<void> _warmFlameArt() async {
    final List<String> flamePaths = <String>[
      AssetPaths.flame(AssetPaths.platformBase),
      AssetPaths.flame(AssetPaths.platformBeam),
      AssetPaths.flame(AssetPaths.dropIndicator),
      AssetPaths.flame(AssetPaths.ballBlue),
      AssetPaths.flame(AssetPaths.ballTurquoise),
      AssetPaths.flame(AssetPaths.ballOrange),
      AssetPaths.flame(AssetPaths.ballMetallic),
      AssetPaths.flame(AssetPaths.bg2),
    ];
    for (final String p in flamePaths) {
      try {
        await Flame.images.load(p);
      } catch (_) {}
    }
    if (!mounted) return;
    try {
      await precacheImage(const AssetImage(AssetPaths.gameNameLogo), context);
    } catch (_) {}
  }

  void _routeToWeb(String link) {
    if (_routed || !mounted) return;
    _routed = true;
    if (widget.registry.shouldPitchPush()) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => NotifPromptPage(
            registry: widget.registry,
            signalHub: widget.signalHub,
            pulse: widget.pulse,
            contentUrl: link,
          ),
        ),
      );
    } else {
      // Returning user bypasses the push-invite screen.
      // Classify the permission state so the tag is never blank.
      Insight.tag(
        'notif_permission',
        widget.registry.pushAllowed()
            ? 'granted'
            : widget.registry.pushLockedByOs()
                ? 'os_denied'
                : 'snoozed',
      );
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => CanvasPage(
            url: link,
            registry: widget.registry,
            signalHub: widget.signalHub,
            pulse: widget.pulse,
          ),
        ),
      );
    }
  }

  void _routeToOffline() {
    if (_routed || !mounted) return;
    _routed = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => NoSignalPage(
          rebuildOnRetry: (_) => EntryPilot(
            registry: widget.registry,
            pulse: widget.pulse,
            tracker: widget.tracker,
            relay: widget.relay,
            signalHub: widget.signalHub,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    final bool landscape = mq.orientation == Orientation.landscape;
    final String bg = landscape
        ? AssetPaths.loadingHorizontal
        : AssetPaths.loadingVertical;

    return Scaffold(
      backgroundColor: AppColors.deepBlue,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(bg, fit: BoxFit.cover),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.center,
                end: Alignment.bottomCenter,
                colors: <Color>[Colors.transparent, Color(0x99000000)],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              // Only bottom inset matters here — landscape side notches
              // are asymmetric and would push the centered bar off-axis.
              left: false,
              top: false,
              right: false,
              minimum: const EdgeInsets.only(bottom: 24),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: landscape ? 90 : 40,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    AnimatedBuilder(
                      animation: _dots,
                      builder: (BuildContext context, _) {
                        final int dots = (_dots.value * 4).floor() % 4;
                        return Text(
                          'Loading${'.' * dots}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                            shadows: <Shadow>[
                              Shadow(
                                color: Colors.black54,
                                offset: Offset(0, 2),
                                blurRadius: 6,
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    _RunBar(value: _bar),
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

class _RunBar extends StatelessWidget {
  const _RunBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext ctx, BoxConstraints c) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(11),
          child: Container(
            height: 14,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.4),
              border: Border.all(color: Colors.white.withValues(alpha: 0.55)),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOut,
                width: c.maxWidth * value.clamp(0.0, 1.0),
                height: double.infinity,
                decoration: BoxDecoration(
                  gradient: AppColors.buttonGradient,
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
