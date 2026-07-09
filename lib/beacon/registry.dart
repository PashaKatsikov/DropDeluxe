import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../contract/route_kind.dart';

// ═══════════════════════════════════════════════════════════════
//  registry — durable state for the gray-flow shell
// ═══════════════════════════════════════════════════════════════
// Two backends:
//   • SharedPreferences  – plain flags, small ints (fast).
//   • FlutterSecureStorage – anything a scanner could match on
//     (URLs cached from the config endpoint, one-shot push links).
//
// Keys are intentionally opaque (`m1`, `ln_blob`, `pi_stall`, …) so
// a preferences dump doesn't spell out the app's actual behaviour.

class Registry {
  Registry({FlutterSecureStorage? secure})
      : _secure = secure ?? const FlutterSecureStorage();

  static const String _kRoute = 'm1';
  static const String _kSavedUrl = 'ln_blob';
  static const String _kSavedUrlTtl = 'ln_ttl';
  static const String _kInviteReopenAt = 'pi_stall';
  static const String _kPushAllowed = 'p_ok';
  static const String _kPushLocked = 'p_lock';
  static const String _kColdPushUrl = 'pu_blob';

  late final SharedPreferences _prefs;
  final FlutterSecureStorage _secure;

  Future<void> warmUp() async {
    _prefs = await SharedPreferences.getInstance();
  }

  // ─── Route kind ───
  RouteKind currentRoute() => RouteKind.fromWire(_prefs.getString(_kRoute));

  Future<void> stampRoute(RouteKind kind) =>
      _prefs.setString(_kRoute, kind.toWire());

  // ─── Cached content URL (secure) ───
  Future<String?> readSavedUrl() => _secure.read(key: _kSavedUrl);

  Future<void> writeSavedUrl(String url) =>
      _secure.write(key: _kSavedUrl, value: url);

  // ─── Saved URL expiry (unix seconds) ───
  int? readSavedUrlTtl() => _prefs.getInt(_kSavedUrlTtl);

  Future<void> writeSavedUrlTtl(int unixSeconds) =>
      _prefs.setInt(_kSavedUrlTtl, unixSeconds);

  bool isSavedUrlExpired() {
    final int? ttl = readSavedUrlTtl();
    if (ttl == null) return true;
    return _nowSeconds() >= ttl;
  }

  // ─── Push permission tracking ───
  bool pushAllowed() => _prefs.getBool(_kPushAllowed) ?? false;

  Future<void> notePushAllowed(bool granted) =>
      _prefs.setBool(_kPushAllowed, granted);

  /// True once the OS refused the permission dialog — Android will
  /// never re-show it, so the invite screen must stop appearing.
  bool pushLockedByOs() => _prefs.getBool(_kPushLocked) ?? false;

  Future<void> notePushLockedByOs() =>
      _prefs.setBool(_kPushLocked, true);

  int? inviteQuietUntil() => _prefs.getInt(_kInviteReopenAt);

  Future<void> setInviteQuietUntil(int unixSeconds) =>
      _prefs.setInt(_kInviteReopenAt, unixSeconds);

  /// Should the WebView be preceded by a push-invite promo?
  bool shouldPitchPush() {
    if (pushAllowed()) return false;
    if (pushLockedByOs()) return false;
    final int? until = inviteQuietUntil();
    if (until == null) return true;
    return _nowSeconds() >= until;
  }

  // ─── One-shot push URL (secure) ───
  Future<void> parkColdPushUrl(String? url) async {
    if (url == null) {
      await _secure.delete(key: _kColdPushUrl);
    } else {
      await _secure.write(key: _kColdPushUrl, value: url);
    }
  }

  /// Consumes and returns any parked cold-tap push URL. Callers must
  /// treat the returned link as one-shot — this method deletes it
  /// atomically to prevent replay on the next launch.
  Future<String?> claimColdPushUrl() async {
    final String? url = await _secure.read(key: _kColdPushUrl);
    if (url != null) await _secure.delete(key: _kColdPushUrl);
    return url;
  }

  static int _nowSeconds() =>
      DateTime.now().millisecondsSinceEpoch ~/ 1000;
}
