import 'package:flutter/material.dart';

import '../beacon/portal_relay.dart';
import '../beacon/pulse_probe.dart';
import '../beacon/registry.dart';
import '../beacon/signal_hub.dart';
import '../beacon/track_sync.dart';
import '../core/app_colors.dart';
import '../keep/setup_deck.dart';
import 'entry_pilot.dart';

/// Root MaterialApp. Owns the long-lived beacons and passes them
/// down to the entry pilot.
class RootContainer extends StatelessWidget {
  const RootContainer({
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
  Widget build(BuildContext context) {
    return MaterialApp(
      title: SetupDeck.humanName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: AppColors.skyTop,
        fontFamily: 'Roboto',
        scaffoldBackgroundColor: AppColors.skyBottom,
      ),
      home: EntryPilot(
        registry: registry,
        pulse: pulse,
        tracker: tracker,
        relay: relay,
        signalHub: signalHub,
      ),
    );
  }
}
