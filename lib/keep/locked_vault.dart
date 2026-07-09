import '../mask/scrambler.dart';

// ═══════════════════════════════════════════════════════════════
//  locked_vault — masked secrets ready for runtime unmasking
// ═══════════════════════════════════════════════════════════════
// Every value below is produced by `dart run tool/cipher_forge.dart`.
// Plaintext must NEVER appear as a literal in this file.
// ═══════════════════════════════════════════════════════════════

// pilotEndpoint  <=  "https://dropdelluxe.com/config.php"
const List<int> _pilotEndpoint = <int>[
  46, 99, 6, 255, 78, 136, 188, 163, 138, 103, 2, 17, 196, 206, 252, 24, 35, 90,
  170, 26, 162, 210, 95, 49, 232, 157, 243, 252, 53, 46, 8, 113, 214, 90,
];

// gcdBase  <=  "https://gcdsdk.appsflyer.com/install_data/v4.0/"
const List<int> _gcdBase = <int>[
  46, 99, 6, 255, 78, 136, 188, 163, 137, 118, 9, 18, 196, 192, 190, 21, 38, 82,
  188, 82, 173, 196, 87, 108, 165, 145, 242, 247, 115, 32, 72, 114, 202, 75,
  207, 236, 162, 181, 133, 10, 17, 152, 236, 87, 107, 105, 28,
];

// chromeTag  <=  "149.0.7683.94"
const List<int> _chromeTag = <int>[
  119, 35, 75, 161, 13, 156, 164, 186, 214, 38, 67, 88, 148,
];

// webkitTag  <=  "537.36"
const List<int> _webkitTag = <int>[
  115, 36, 69, 161, 14, 132,
];

// trackerKey  <=  "7hxvuG2coWmnGh9B3Zpi2a"
const List<int> _trackerKey = <int>[
  113, 127, 10, 249, 72, 245, 161, 239, 129, 66, 0, 15, 231, 195, 169, 54,
  101, 120, 191, 93, 243, 220,
];

// messagingId  <=  "863302728855"
const List<int> _messagingId = <int>[
  126, 33, 65, 188, 13, 128, 164, 190, 214, 45, 88, 84,
];

String revealPilotEndpoint() => unmask(_pilotEndpoint);
String revealTrackerKey() => unmask(_trackerKey);
String revealMessagingId() => unmask(_messagingId);
String revealChromeTag() => unmask(_chromeTag);
String revealWebkitTag() => unmask(_webkitTag);

/// Builds the GCD (Get Conversion Data) refresh URL.
/// Returns "" if the base URL is not yet packed.
String buildGcdRefreshUrl(String appIdentifier, String deviceId) {
  final String base = unmask(_gcdBase);
  if (base.isEmpty) return '';
  return '$base$appIdentifier?devkey=${revealTrackerKey()}&device_id=$deviceId';
}
