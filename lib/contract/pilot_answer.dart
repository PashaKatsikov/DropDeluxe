/// Parsed verdict from the config endpoint.
///
/// Wire format is `{ ok, url, expires, message }` — field names are
/// re-labelled here but the JSON keys are read/written verbatim.
class PilotAnswer {
  const PilotAnswer({
    required this.greenLight,
    this.destination,
    this.note,
    this.expiryUnixSeconds,
  });

  /// Backend `ok` — true means load [destination] in the WebView.
  final bool greenLight;

  /// Backend `url` — content URL to load.
  final String? destination;

  /// Backend `message` — diagnostic note (e.g. "organic", "no data").
  final String? note;

  /// Backend `expires` — unix seconds after which [destination] should
  /// be refreshed by a new config call.
  final int? expiryUnixSeconds;

  factory PilotAnswer.fromWire(Map<String, dynamic> wire) {
    return PilotAnswer(
      greenLight: wire['ok'] as bool? ?? false,
      destination: wire['url'] as String?,
      note: wire['message'] as String?,
      expiryUnixSeconds: wire['expires'] as int?,
    );
  }

  factory PilotAnswer.decline(String reason) =>
      PilotAnswer(greenLight: false, note: reason);

  bool get hasDestination =>
      destination != null && destination!.trim().isNotEmpty;
}
