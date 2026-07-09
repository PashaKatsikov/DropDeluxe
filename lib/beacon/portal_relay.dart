import 'dart:convert';

import '../contract/pilot_answer.dart';
import '../keep/setup_deck.dart';
import 'agent_smith.dart';
import 'registry.dart';

// ┌───────────────────────────────────────────────────────────┐
// │  portal_relay — POSTs the config body, decodes the verdict │
// └───────────────────────────────────────────────────────────┘
// On an allowed reply the destination + ttl are stashed in the
// registry so returning launches can survive a temporary network
// failure by loading the last-known-good URL.
//
// Missing endpoint / non-200 / network exception → decline. Callers
// must map "decline" to the offline game path (first launch) or to
// the cached URL (returning launch), never to a retry loop.

class PortalRelay {
  PortalRelay(this._registry);

  final Registry _registry;

  Future<PilotAnswer> query(Map<String, dynamic> body) async {
    final String endpoint = SetupDeck.pilotEndpoint;
    if (endpoint.isEmpty) {
      return PilotAnswer.decline('missing-endpoint');
    }

    try {
      final resp = await agentClient
          .post(
            Uri.parse(endpoint),
            headers: <String, String>{
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));

      if (resp.statusCode != 200) {
        return PilotAnswer.decline('http-${resp.statusCode}');
      }

      final Map<String, dynamic> wire =
          jsonDecode(resp.body) as Map<String, dynamic>;
      final PilotAnswer answer = PilotAnswer.fromWire(wire);

      if (answer.greenLight && answer.hasDestination) {
        await _registry.writeSavedUrl(answer.destination!);
        if (answer.expiryUnixSeconds != null) {
          await _registry.writeSavedUrlTtl(answer.expiryUnixSeconds!);
        }
      }
      return answer;
    } catch (e) {
      return PilotAnswer.decline(e.toString());
    }
  }

  Future<String?> cachedDestination() => _registry.readSavedUrl();
}
