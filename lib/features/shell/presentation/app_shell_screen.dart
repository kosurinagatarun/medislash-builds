import "dart:async";

import "package:app_links/app_links.dart";
import "package:flutter/foundation.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "package:medislashapk/core/constants/app_strings.dart";
import "package:medislashapk/core/network/connectivity_providers.dart";
import "package:medislashapk/core/utils/domain_policy.dart";
import "package:medislashapk/features/webview/presentation/medislash_web_engine.dart";
import "package:medislashapk/features/webview/presentation/webview_providers.dart";

/// Material 3 shell wrapping the WebView with navigation, offline handling,
/// and Android back ergonomics.
final class AppShellScreen extends ConsumerStatefulWidget {
  const AppShellScreen({super.key, this.initialLoadUrl});

  /// Optional deep link boot URL (https://medislash.in/...).
  final String? initialLoadUrl;

  @override
  ConsumerState<AppShellScreen> createState() => _AppShellScreenState();
}

final class _AppShellScreenState extends ConsumerState<AppShellScreen> {
  DateTime? _lastBack;
  StreamSubscription<Uri>? _linkSub;

  @override
  void initState() {
    super.initState();
    _linkSub = AppLinks().uriLinkStream.listen((uri) {
      if (!isMedislashHost(uri)) return;
      ref.read(navigationUrlProvider.notifier).state = uri.toString();
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final boot = widget.initialLoadUrl;
      if (boot != null && boot.isNotEmpty) {
        ref.read(navigationUrlProvider.notifier).state = boot;
      }
    });
  }

  @override
  void dispose() {
    unawaited(_linkSub?.cancel());
    super.dispose();
  }

  Future<void> _handleBack() async {
    final ctrl = ref.read(webControllerProvider);
    if (await ctrl?.canGoBack() ?? false) {
      await ctrl!.goBack();
      return;
    }
    final now = DateTime.now();
    if (_lastBack == null ||
        now.difference(_lastBack!) > const Duration(seconds: 2)) {
      _lastBack = now;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppStrings.exitHint),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }
    await SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final connectivity = ref.watch(connectivityStreamProvider);
    final online = connectivity.when<bool>(
      data: isOnline,
      error: (Object e, StackTrace stackTrace) {
        if (kDebugMode) {
          debugPrint("connectivity error: $e\n$stackTrace");
        }
        return true;
      },
      loading: () => true,
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        await _handleBack();
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        body: Padding(
          // Keep top status bar area visible and add slight breathing space.
          padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 8),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 380),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: online
                ? const MedislashWebEngine(key: ValueKey("online-shell"))
                : _OfflineRecovery(
                    key: const ValueKey("offline-shell"),
                    onRetry: () {
                      ref.invalidate(connectivityStreamProvider);
                    },
                  ),
          ),
        ),
      ),
    );
  }
}

final class _OfflineRecovery extends StatelessWidget {
  const _OfflineRecovery({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.cloud_off_rounded,
                size: 56,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text(
                AppStrings.offlineTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                AppStrings.offlineBody,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 28),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.wifi_rounded),
                label: Text(AppStrings.retry),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
