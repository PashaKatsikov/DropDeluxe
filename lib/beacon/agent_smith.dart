import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:http/http.dart' as http;

import '../keep/locked_vault.dart';

// ┌───────────────────────────────────────────────────────────┐
// │  agent_smith — HTTP client wearing a real-device UA        │
// └───────────────────────────────────────────────────────────┘
// The forged User-Agent is used by BOTH the config POST and the
// WebView so partner backends see one consistent identity.
//
// Rule (per TZ): the UA MUST advertise the human-friendly Android
// release ("Android 15") — never the SDK level. `AndroidDeviceInfo`
// exposes both fields; we intentionally read `.version.release`.

class MaskedNetClient extends http.BaseClient {
  final http.Client _inner = http.Client();
  String _userAgent = _fallbackUa;

  /// Composed once via [prime]; safe to read afterwards.
  String get userAgent => _userAgent;

  Future<void> prime() async {
    final String chrome = _orElse(revealChromeTag(), '149.0.0.0');
    final String webkit = _orElse(revealWebkitTag(), '537.36');

    try {
      final DeviceInfoPlugin plugin = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final AndroidDeviceInfo info = await plugin.androidInfo;
        // Android release string ("15", "14"), not the SDK level.
        final String release = info.version.release;
        final String display =
            info.display.isNotEmpty ? info.display : info.id;
        _userAgent = 'Mozilla/5.0 (Linux; Android $release; '
            '${info.brand} ${info.model} Build/$display) '
            'AppleWebKit/$webkit (KHTML, like Gecko) '
            'Chrome/$chrome Mobile Safari/$webkit';
      } else if (Platform.isIOS) {
        final IosDeviceInfo info = await plugin.iosInfo;
        final String iosNum = info.systemVersion.replaceAll('.', '_');
        _userAgent = 'Mozilla/5.0 (iPhone; CPU iPhone OS $iosNum '
            'like Mac OS X) AppleWebKit/$webkit (KHTML, like Gecko) '
            'Version/${info.systemVersion} Mobile/15E148 Safari/$webkit';
      }
    } catch (_) {
      // Device info failed → keep the neutral fallback.
    }
  }

  static const String _fallbackUa =
      'Mozilla/5.0 (Linux; Android 15; Pixel 8 Build/AP3A.240905.015) '
      'AppleWebKit/537.36 (KHTML, like Gecko) '
      'Chrome/149.0.0.0 Mobile Safari/537.36';

  static String _orElse(String v, String fallback) =>
      v.isEmpty ? fallback : v;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.putIfAbsent('User-Agent', () => _userAgent);
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}

/// Shared instance — construct once in main(), inject into every
/// beacon that needs to make an outgoing request.
final MaskedNetClient agentClient = MaskedNetClient();
