import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:appsflyer_sdk/appsflyer_sdk.dart';
import 'package:flutter/foundation.dart';

import '../keep/locked_vault.dart';
import '../keep/setup_deck.dart';
import 'agent_smith.dart';

// ┌───────────────────────────────────────────────────────────┐
// │  track_sync — AppsFlyer attribution glue                   │
// └───────────────────────────────────────────────────────────┘
// Collects install conversion data, deep-link + app-open events,
// then folds them into the config request body.
//
// Organic-false-positive guard: when the SDK reports
// `af_status == "Organic"` on the first callback, we wait a few
// seconds and re-query the GCD endpoint. Real Organic installs
// never flip to Non-organic; this covers the race where the SDK
// fired before attribution finished on the server.
//
// No tracker key → the futures short-circuit with an empty map so
// the routing pipeline doesn't stall for 30 s at boot.

class TrackSync {
  AppsflyerSdk? _sdk;

  Map<String, dynamic>? _install;
  Map<String, dynamic>? _deepLink;
  Map<String, dynamic>? _appOpen;

  final Completer<Map<String, dynamic>> _installArrived =
      Completer<Map<String, dynamic>>();
  final Completer<void> _deepLinkArrived = Completer<void>();

  bool _kicked = false;

  Future<void> kick() async {
    if (_kicked) return;
    _kicked = true;

    final String devKey = SetupDeck.trackerKey;
    if (devKey.isEmpty) {
      _finishInstall(<String, dynamic>{});
      _finishDeepLink();
      return;
    }

    final AppsFlyerOptions opts = AppsFlyerOptions(
      afDevKey: devKey,
      appId: SetupDeck.iosStoreId,
      showDebug: kDebugMode,
      timeToWaitForATTUserAuthorization: 10,
    );

    final AppsflyerSdk sdk = AppsflyerSdk(opts);
    _sdk = sdk;

    sdk.onInstallConversionData((dynamic res) async {
      final Map<String, dynamic> payload = _flatten(res);
      final String? afStatus = payload['af_status']?.toString();
      if (afStatus == 'Organic') {
        await Future<void>.delayed(
          Duration(seconds: SetupDeck.organicDoubleCheckSeconds),
        );
        final Map<String, dynamic>? recheck = await _refreshViaGcd();
        _install = recheck ?? payload;
      } else {
        _install = payload;
      }
      _finishInstall(_install ?? <String, dynamic>{});
    });

    sdk.onAppOpenAttribution((dynamic res) {
      _appOpen = _flatten(res);
    });

    sdk.onDeepLinking((DeepLinkResult event) {
      final Map<String, dynamic>? click = event.deepLink?.clickEvent;
      if (click != null) _deepLink = Map<String, dynamic>.from(click);
      _finishDeepLink();
    });

    try {
      await sdk.initSdk(
        registerConversionDataCallback: true,
        registerOnAppOpenAttributionCallback: true,
        registerOnDeepLinkingCallback: true,
      );
    } catch (_) {
      _finishInstall(<String, dynamic>{});
      _finishDeepLink();
    }
  }

  Future<Map<String, dynamic>> waitInstall({int seconds = 30}) {
    return _installArrived.future.timeout(
      Duration(seconds: seconds),
      onTimeout: () => <String, dynamic>{},
    );
  }

  Future<void> waitDeepLink() {
    return _deepLinkArrived.future
        .timeout(const Duration(seconds: 5), onTimeout: () {});
  }

  Future<String?> uid() async {
    if (_sdk == null) return null;
    try {
      return await _sdk!.getAppsFlyerUID();
    } catch (_) {
      return null;
    }
  }

  /// Merges every attribution source with device-side fields into the
  /// flat JSON body the config endpoint expects. Rule: never rename,
  /// drop or mutate a key delivered by AppsFlyer — device-side fields
  /// added last, overwriting duplicates.
  Future<Map<String, dynamic>> composeConfigBody({
    required String locale,
    String? pushToken,
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{};

    if (_install != null) body.addAll(_install!);
    _deepLink?.forEach(
      (String k, dynamic v) => body.putIfAbsent(k, () => v),
    );
    _appOpen?.forEach(
      (String k, dynamic v) => body.putIfAbsent(k, () => v),
    );

    body['af_id'] = await uid() ?? '';
    body['bundle_id'] = SetupDeck.bundleName;
    body['os'] = Platform.isAndroid ? 'Android' : 'iOS';
    body['store_id'] = SetupDeck.storeName;
    body['locale'] = locale;

    if (pushToken != null && pushToken.isNotEmpty) {
      body['push_token'] = pushToken;
    }
    final String projectId = SetupDeck.messagingId;
    if (projectId.isNotEmpty) {
      body['firebase_project_id'] = projectId;
    }

    if (kDebugMode) {
      debugPrint('[TrackSync] config body: ${jsonEncode(body)}');
    }
    return body;
  }

  Future<Map<String, dynamic>?> _refreshViaGcd() async {
    try {
      final String? deviceId = await uid();
      if (deviceId == null) return null;
      final String appId = Platform.isIOS
          ? SetupDeck.iosStoreId
          : SetupDeck.bundleName;
      final String url = buildGcdRefreshUrl(appId, deviceId);
      if (url.isEmpty) return null;

      final resp = await agentClient
          .get(
            Uri.parse(url),
            headers: <String, String>{
              'authorization': 'Bearer ${SetupDeck.trackerKey}',
            },
          )
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) {
        return jsonDecode(resp.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  void _finishInstall(Map<String, dynamic> data) {
    if (!_installArrived.isCompleted) _installArrived.complete(data);
  }

  void _finishDeepLink() {
    if (!_deepLinkArrived.isCompleted) _deepLinkArrived.complete();
  }

  static Map<String, dynamic> _flatten(dynamic raw) {
    if (raw is! Map) return <String, dynamic>{};
    final dynamic inner = raw['payload'] ?? raw['data'] ?? raw;
    if (inner is Map) {
      return inner.map<String, dynamic>(
        (dynamic k, dynamic v) => MapEntry<String, dynamic>(k.toString(), v),
      );
    }
    return <String, dynamic>{};
  }
}
