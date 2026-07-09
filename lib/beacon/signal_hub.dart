import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'agent_smith.dart';
import 'registry.dart';

// ═══════════════════════════════════════════════════════════════
//  signal_hub — Firebase Messaging + local notification rendering
// ═══════════════════════════════════════════════════════════════
// The push channel id declared here MUST match the meta-data value
// `com.google.firebase.messaging.default_notification_channel_id`
// in AndroidManifest.xml — keep both in sync (per-project unique).
//
// Cold taps (app was killed) park the deep-link URL in the registry
// so [EntryPilot] can consume it on next boot. Warm taps deliver
// the URL live via [onDropUrl] without persisting.
//
// The small icon is a fire vector shipped in res/drawable — never
// the launcher icon.

const String kSignalChannelId = 'dd_pings_v1';
const String kSignalChannelName = 'Drop Deluxe alerts';
const String _smallIcon = '@drawable/ic_notification';

@pragma('vm:entry-point')
Future<void> _isolateBg(RemoteMessage message) async {
  // OS renders the payload; tap handling happens on resume/boot.
}

class SignalHub {
  SignalHub(this._registry);

  final Registry _registry;
  final FlutterLocalNotificationsPlugin _tray =
      FlutterLocalNotificationsPlugin();
  FirebaseMessaging? _messaging;
  String? _tokenCache;
  bool _wired = false;

  /// Delivered on warm taps (background / foreground) — the URL is
  /// one-shot and must NOT be persisted (see push routing spec).
  void Function(String url)? onDropUrl;

  /// Fired when FCM rotates the token — re-POST the config body so
  /// the backend targets the current registration.
  void Function(String token)? onTokenChurn;

  String? get token => _tokenCache;

  Future<void> boot() async {
    if (_wired) return;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _messaging = FirebaseMessaging.instance;
      FirebaseMessaging.onBackgroundMessage(_isolateBg);

      await _wireLocalTray();

      _tokenCache = await _messaging!.getToken();
      _messaging!.onTokenRefresh.listen((String t) {
        _tokenCache = t;
        onTokenChurn?.call(t);
      });

      FirebaseMessaging.onMessage.listen(_onForeground);
      FirebaseMessaging.onMessageOpenedApp.listen(_onWarmTap);

      final RemoteMessage? initial = await _messaging!.getInitialMessage();
      if (initial != null) _onColdTap(initial);

      _wired = true;
    } catch (_) {
      // Firebase not configured yet — leaving the hub dormant is fine,
      // the config request will simply omit push_token.
    }
  }

  Future<void> _wireLocalTray() async {
    const AndroidInitializationSettings android =
        AndroidInitializationSettings(_smallIcon);
    const DarwinInitializationSettings ios = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _tray.initialize(
      InitializationSettings(android: android, iOS: ios),
      onDidReceiveNotificationResponse: (NotificationResponse resp) {
        final String? payload = resp.payload;
        if (payload == null || payload.isEmpty) return;
        try {
          final Map<String, dynamic> data =
              jsonDecode(payload) as Map<String, dynamic>;
          final String? url = data['url'] as String?;
          if (url != null && url.isNotEmpty) onDropUrl?.call(url);
        } catch (_) {}
      },
    );

    if (Platform.isAndroid) {
      final AndroidFlutterLocalNotificationsPlugin? droid =
          _tray.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await droid?.createNotificationChannel(
        const AndroidNotificationChannel(
          kSignalChannelId,
          kSignalChannelName,
          description: 'Updates, offers and event pings',
          importance: Importance.high,
        ),
      );
    }
  }

  /// Requests the OS notification dialog (Android 13+). Records the
  /// OS-denied flag so the invite screen never returns after a hard
  /// refusal.
  Future<bool> askPermission() async {
    if (_messaging == null) return false;
    final NotificationSettings settings = await _messaging!.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    final AuthorizationStatus status = settings.authorizationStatus;
    final bool granted = status == AuthorizationStatus.authorized ||
        status == AuthorizationStatus.provisional;

    await _registry.notePushAllowed(granted);
    if (status == AuthorizationStatus.denied) {
      await _registry.notePushLockedByOs();
    }
    return granted;
  }

  void _onForeground(RemoteMessage message) async {
    final RemoteNotification? n = message.notification;
    if (n == null || !Platform.isAndroid) return;

    AndroidNotificationDetails? details;
    final String? bigPic = n.android?.imageUrl;
    if (bigPic != null && bigPic.isNotEmpty) {
      final Uint8List? bytes = await _grabImage(bigPic);
      if (bytes != null) {
        details = AndroidNotificationDetails(
          kSignalChannelId,
          kSignalChannelName,
          importance: Importance.high,
          priority: Priority.high,
          icon: _smallIcon,
          styleInformation: BigPictureStyleInformation(
            ByteArrayAndroidBitmap(bytes),
            largeIcon:
                const DrawableResourceAndroidBitmap('@mipmap/launcher_icon'),
          ),
        );
      }
    }

    details ??= const AndroidNotificationDetails(
      kSignalChannelId,
      kSignalChannelName,
      importance: Importance.high,
      priority: Priority.high,
      icon: _smallIcon,
    );

    await _tray.show(
      n.hashCode,
      n.title,
      n.body,
      NotificationDetails(android: details),
      payload: message.data.isNotEmpty ? jsonEncode(message.data) : null,
    );
  }

  void _onColdTap(RemoteMessage message) {
    final String? url = message.data['url'] as String?;
    if (url != null && url.isNotEmpty) {
      _registry.parkColdPushUrl(url);
    }
  }

  void _onWarmTap(RemoteMessage message) {
    final String? url = message.data['url'] as String?;
    if (url != null && url.isNotEmpty) {
      onDropUrl?.call(url);
    }
  }

  Future<Uint8List?> _grabImage(String url) async {
    try {
      final resp = await agentClient
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) return resp.bodyBytes;
    } catch (_) {}
    return null;
  }
}
