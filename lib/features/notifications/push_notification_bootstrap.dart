import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/api/api_client.dart';
import "dart:async";

import "package:firebase_core/firebase_core.dart";
import "package:firebase_messaging/firebase_messaging.dart";
import "package:flutter/foundation.dart";

import "package:medislashapk/firebase_options.dart";
import "package:medislashapk/features/notifications/local_notification_service.dart";
import "package:medislashapk/core/routing/deep_link_router_bridge.dart";

/// Background handler MUST be top-level or static tear-off.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  } catch (e, st) {
    debugPrint('FCM bg init skipped: $e\n$st');
    return;
  }
  debugPrint('FCM background: ${message.messageId}');
}

/// Wires Firebase Messaging when options + native config are valid.
///
/// Keep [firebaseMessagingBackgroundHandler] registered in parallel for
/// terminate-state delivery on Android/iOS once configured.
final class PushNotificationBootstrap {
  PushNotificationBootstrap._();

  /// Topic the portal broadcasts to (same name as the website).
  static const broadcastTopic = 'PATIENT_APP';

  static final _ready = Completer<void>();
  static ApiClient? _api;
  static String? _userId;

  /// Saves this phone's push token to the account, now or as soon as Firebase has started.
  static Future<void> signedIn(ApiClient api, String userId) async {
    _api = api;
    _userId = userId;
    await _ready.future;
    await _sendToken();
  }

  /// Stops this phone receiving the previous account's notifications.
  static Future<void> signedOut() async {
    _api = null;
    _userId = null;
    if (!_ready.isCompleted) return;
    try {
      await FirebaseMessaging.instance.deleteToken();
      await FirebaseMessaging.instance.subscribeToTopic(broadcastTopic);
    } catch (e) {
      debugPrint('Push sign-out skipped: $e');
    }
  }

  static Future<void> _sendToken() async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      final api = _api;
      final userId = _userId;
      if (token == null || api == null || userId == null) return;
      await api.post(ApiEndpoints.updateUser, auth: true, data: {'id': userId, 'fcm': token});
    } catch (e) {
      // iPhone: the token may not exist yet; onTokenRefresh delivers it.
      debugPrint('Push token not saved: $e');
    }
  }

  static String? linkOf(Map<String, dynamic> data) =>
      (data['deeplink'] ?? data['deep_link'] ?? data['link'] ?? data['url'])?.toString();

  static Future<void> init() async {
    if (kIsWeb) {
      debugPrint('PushNotificationBootstrap: skipped on web');
      return;
    }

    try {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    } catch (e, st) {
      debugPrint(
        'PushNotificationBootstrap: Firebase init skipped '
        '(add google-services + flutterfire configure). $e',
      );
      debugPrint('$st');
      return;
    }

    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    final messaging = FirebaseMessaging.instance;

    await messaging.requestPermission(
      alert: true,
      announcement: false,
      badge: true,
      carPlay: false,
      criticalAlert: false,
      provisional: false,
      sound: true,
    );

    FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
      final notification = message.notification;
      final deeplink = linkOf(message.data);
      await LocalNotificationService.showSimple(
        title: notification?.title ?? message.data['title']?.toString() ?? 'Medislash',
        body: notification?.body ?? message.data['body']?.toString() ?? '',
        payload: deeplink,
      );
    });

    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      final deeplink = linkOf(message.data);
      DeepLinkRouterBridge.navigate(deeplink);
    });

    final initialMessage = await messaging.getInitialMessage();
    if (initialMessage != null) {
      final deeplink = linkOf(initialMessage.data);
      DeepLinkRouterBridge.navigate(deeplink);
    }

    messaging.onTokenRefresh.listen((_) => _sendToken());
    _ready.complete();
    try {
      await messaging.subscribeToTopic(broadcastTopic);
    } catch (e) {
      debugPrint('Push topic not joined: $e');
    }
  }
}
