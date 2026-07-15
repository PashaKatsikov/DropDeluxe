import 'package:clarity_flutter/clarity_flutter.dart';

import '../keep/insight_env.dart';

// ═══════════════════════════════════════════════════════════════
//  Insight — crash-safe facade over Microsoft Clarity
// ═══════════════════════════════════════════════════════════════
// Session replay captures the native Flutter surface (loading,
// push-invite, offline, and the WebView container). The DOM inside
// the WebView is invisible to replay — hence the JS probe in
// CanvasPage that bridges funnel events back over a JavaScriptChannel.
//
// Every call here is wrapped in _guard() so a Clarity SDK failure
// can never crash or stall the gray-flow routing pipeline.
// ═══════════════════════════════════════════════════════════════

class Insight {
  const Insight._();

  static ClarityConfig get config => ClarityConfig(
        projectId: kClarityProjectId,
        logLevel: LogLevel.None,
      );

  /// Groups the session by AppsFlyer id and attaches attribution tags.
  /// No-op on a null/empty id so a missing af_id never wipes a valid
  /// custom user id that was already set.
  static void identify(
    String? aid, {
    Map<String, String> tags = const <String, String>{},
  }) {
    if (aid != null && aid.isNotEmpty) {
      _guard(() => Clarity.setCustomUserId(_clip(aid, 255)));
      tag('aid', aid);
    }
    tags.forEach(tag);
  }

  /// Marks the current native screen: sets the screen name label AND
  /// emits a per-screen event AND updates the sticky `last_screen` tag.
  /// Use this whenever the user arrives on a new native screen.
  static void screen(String name) {
    screenName(name);
    event('screen_$name');
  }

  /// Sets the Clarity screen label + mirrors it into `last_screen`.
  /// The dashboard keeps the LAST value of a tag per session, so
  /// filtering by `last_screen` shows exactly which screen the user
  /// was on when they dropped off.
  static void screenName(String name) => _guard(() {
        Clarity.setCurrentScreenName(_clip(name, 255));
        Clarity.setCustomTag('last_screen', _clip(name, 255));
      });

  /// Emits a named custom event (≤ 254 chars).
  static void event(String name) =>
      _guard(() => Clarity.sendCustomEvent(_clip(name, 254)));

  /// Attaches a key→value tag to the current session (≤ 255 chars each).
  /// Empty values are silently ignored.
  static void tag(String key, String value) {
    if (value.isEmpty) return;
    _guard(() => Clarity.setCustomTag(key, _clip(value, 255)));
  }

  static String _clip(String v, int max) =>
      v.length <= max ? v : v.substring(0, max);

  static void _guard(void Function() body) {
    try {
      body();
    } catch (_) {}
  }
}
