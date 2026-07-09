import 'locked_vault.dart';
import 'public_links.dart';

// ─────────────────────────────────────────────────────────────
//  setup_deck — canonical app-wide identity and switches
// ─────────────────────────────────────────────────────────────
// Every module resolves identity strings and endpoints through
// this class so a single edit propagates everywhere. Sensitive
// values flow lazily via [locked_vault]; identity values are plain.
//
// [DECISION LOG]
//   • Drop Deluxe is a casual physics/balance arcade — NOT a slot,
//     NOT a crash/aviator theme. Per the gray-flow UA contract we
//     therefore do NOT append the `appid/ appname/` suffix to the
//     forged User-Agent. Adding a suffix on a non-slot build
//     corrupts partner attribution and flags the install.

class SetupDeck {
  SetupDeck._();

  // ── Identity ──
  static const String bundleName = 'com.dropdelux.dropdeluxgame';
  static const String storeName = 'com.dropdelux.dropdeluxgame';
  static const String humanName = 'Drop Deluxe';

  // iOS store id (unused on Android — keep empty).
  static const String iosStoreId = '';

  // ── Lazy secrets (empty until the manager delivers credentials) ──
  static String get pilotEndpoint => revealPilotEndpoint();
  static String get trackerKey => revealTrackerKey();
  static String get messagingId => revealMessagingId();

  // ── Public URLs (see keep/public_links.dart) ──
  static const String privacyUrl = publicPrivacyPolicy;
  static const String supportUrl = publicSupportPage;
  static const String homeUrl = publicHomeSite;

  // ── Behaviour knobs ──
  // Re-invite the user to enable push after they skipped, in seconds.
  // Three days per TZ — do not lower without approval.
  static const int inviteQuietPeriodSeconds = 3 * 24 * 60 * 60;

  // Wait this many seconds before double-checking attribution via GCD
  // when the first AppsFlyer callback reports Organic. Real Organic
  // installs never flip to Non-organic — this covers the rare paid
  // install that arrives with a stale conversion payload.
  static const int organicDoubleCheckSeconds = 5;
}
