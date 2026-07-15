import 'package:clarity_flutter/clarity_flutter.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flame/flame.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'beacon/agent_smith.dart';
import 'beacon/insight.dart';
import 'beacon/portal_relay.dart';
import 'beacon/pulse_probe.dart';
import 'beacon/registry.dart';
import 'beacon/signal_hub.dart';
import 'beacon/track_sync.dart';
import 'orbit/root_container.dart';

// ┌───────────────────────────────────────────────────────────┐
// │  main — bootstrap                                          │
// └───────────────────────────────────────────────────────────┘
// Boot order (do NOT reshuffle without reading the routing spec):
//   1. WidgetsFlutterBinding — plugin calls need it first.
//   2. Firebase + AppCheck   — wrapped in try/catch so the app
//      still boots without google-services.json (the config
//      request will simply omit push_token / firebase_project_id).
//   3. Flame image cache prefix — the game asset paths are relative
//      to `assets/`, not the default `assets/images/`.
//   4. Every orientation allowed — the loading + WebView screens
//      rotate freely; the entry pilot re-locks to portrait once it
//      routes to the game.
//   5. Transparent status bar with light glyphs — the loading
//      artwork bleeds edge-to-edge.
//   6. `agentClient.prime()` — must precede any beacon that makes
//      an outgoing request (they share the primed User-Agent).
//   7. `registry.warmUp()` — reads SharedPreferences into memory so
//      the pilot can decide route synchronously on the first frame.

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp();
    await FirebaseAppCheck.instance.activate(
      androidProvider: kDebugMode
          ? AndroidProvider.debug
          : AndroidProvider.playIntegrity,
    );
  } catch (_) {}

  Flame.images.prefix = 'assets/';

  await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );

  await agentClient.prime();

  final Registry registry = Registry();
  await registry.warmUp();

  final PulseProbe pulse = PulseProbe();
  final TrackSync tracker = TrackSync();
  final PortalRelay relay = PortalRelay(registry);
  final SignalHub signalHub = SignalHub(registry);

  runApp(ClarityWidget(
    clarityConfig: Insight.config,
    app: RootContainer(
      registry: registry,
      pulse: pulse,
      tracker: tracker,
      relay: relay,
      signalHub: signalHub,
    ),
  ));
}
