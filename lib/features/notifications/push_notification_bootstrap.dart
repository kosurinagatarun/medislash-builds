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
      final deeplink = message.data['deeplink']?.toString() ??
          message.data['link']?.toString() ??
          message.data['url']?.toString();
      await LocalNotificationService.showSimple(
        title: notification?.title ?? message.data['title']?.toString() ?? 'Medislash',
        body: notification?.body ?? message.data['body']?.toString() ?? '',
        payload: deeplink,
      );
    });

    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      final deeplink = message.data['deeplink']?.toString() ??
          message.data['link']?.toString() ??
          message.data['url']?.toString();
      DeepLinkRouterBridge.navigate(deeplink);
    });

    final initialMessage = await messaging.getInitialMessage();
    if (initialMessage != null) {
      final deeplink = initialMessage.data['deeplink']?.toString() ??
          initialMessage.data['link']?.toString() ??
          initialMessage.data['url']?.toString();
      DeepLinkRouterBridge.navigate(deeplink);
    }

    // ignore: discarded_futures
    messaging.onTokenRefresh.listen((t) => debugPrint('FCM token: $t'));
    final token = await messaging.getToken();
    debugPrint('PushNotificationBootstrap: initial token=${token ?? "null"}');
  }
}
