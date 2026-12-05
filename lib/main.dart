import "dart:async";

import "package:flutter/foundation.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:permission_handler/permission_handler.dart";

import "package:medislashapk/app.dart";
import "package:medislashapk/core/theme/app_theme.dart";
import "package:medislashapk/core/theme/appearance.dart";
import "package:medislashapk/core/api/api_client.dart";
import "package:medislashapk/features/notifications/local_notification_service.dart";
import "package:medislashapk/features/notifications/push_notification_bootstrap.dart";
import "package:medislashapk/features/onboarding/data/onboarding_providers.dart";

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (kDebugMode) {
    debugPrint('Medislash API base URL: ${normalizeApiBaseUrl(kApiBaseUrl)}');
  }

  // Only prefs needed before routing — everything else after runApp.
  final onboardingDone = await loadOnboardingDone();
  final appearance = await loadAppearance();
  AppColors.dark = isDarkFor(appearance, WidgetsBinding.instance.platformDispatcher.platformBrightness);

  runApp(
    ProviderScope(
      overrides: [
        onboardingDoneProvider.overrideWith((ref) => onboardingDone),
        appearanceProvider.overrideWith((ref) => appearance),
      ],
      child: const MedislashApp(),
    ),
  );

  // Defer native-only work so cold start never waits on plugins.
  if (!kIsWeb) {
    unawaited(
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]),
    );
    unawaited(LocalNotificationService.init());
    unawaited(PushNotificationBootstrap.init());
    if (defaultTargetPlatform == TargetPlatform.android) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(Permission.notification.request());
      });
    }
  }
}
