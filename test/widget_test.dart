import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drop_deluxe/beacon/portal_relay.dart';
import 'package:drop_deluxe/beacon/pulse_probe.dart';
import 'package:drop_deluxe/beacon/registry.dart';
import 'package:drop_deluxe/beacon/signal_hub.dart';
import 'package:drop_deluxe/beacon/track_sync.dart';
import 'package:drop_deluxe/orbit/root_container.dart';

void main() {
  testWidgets('App boots to the loading pilot', (tester) async {
    final registry = Registry();
    // warmUp() reads SharedPreferences which can't be initialised in
    // the plain test harness; skipping it is fine because the test
    // only pumps one frame and never lets the pilot read the route.
    final container = RootContainer(
      registry: registry,
      pulse: PulseProbe(),
      tracker: TrackSync(),
      relay: PortalRelay(registry),
      signalHub: SignalHub(registry),
    );

    await tester.pumpWidget(container);
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
