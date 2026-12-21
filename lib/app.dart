import 'package:medislashapk/features/notifications/push_notification_bootstrap.dart';
import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/api/api_client.dart';
import "dart:async";

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "package:medislashapk/core/constants/app_strings.dart";
import "package:medislashapk/core/routing/app_router.dart";
import "package:medislashapk/core/routing/deep_link_listener.dart";
import "package:medislashapk/core/routing/pending_link.dart";
import "package:medislashapk/core/routing/route_paths.dart";
import "package:medislashapk/features/onboarding/data/onboarding_providers.dart";
import "package:medislashapk/core/theme/app_theme.dart";
import "package:medislashapk/core/theme/appearance.dart";
import "package:medislashapk/features/splash/presentation/splash_screen.dart";
import "package:medislashapk/shared/widgets/app_widgets.dart";

/// Opens a linked page: tabs directly, anything else on top of Home so Back works.
void openLink(WidgetRef ref, String path) {
  if (!ref.read(onboardingDoneProvider)) {
    PendingLink.keep(path);
    return;
  }
  final router = ref.read(appRouterProvider);
  if (kTabPaths.contains(Uri.parse(path).path)) {
    router.go(path);
  } else {
    router.go(RoutePaths.home);
    router.push(path);
  }
}

final class MedislashApp extends ConsumerWidget {
  const MedislashApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final dark = isDarkFor(ref.watch(appearanceProvider), MediaQuery.platformBrightnessOf(context));
    if (AppColors.dark != dark) {
      AppColors.dark = dark;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) rebuildDescendants(context);
      });
    }
    ref.listen(authStateProvider.select((s) => s.user?.id), (previous, id) {
      if (id != null) {
        unawaited(PushNotificationBootstrap.signedIn(ref.read(apiClientProvider), '$id'));
      } else if (previous != null) {
        unawaited(PushNotificationBootstrap.signedOut());
      }
    });
    return DeepLinkListener(
      onPath: (path) => openLink(ref, path),
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        title: AppStrings.appTitle,
        theme: AppTheme.current(),
        routerConfig: router,
        builder: (context, child) => OpeningOverlay(
          child: AppExperienceWrapper(
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}
