import "package:connectivity_plus/connectivity_plus.dart";
import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";

import "package:medislashapk/core/api/api_client.dart";
import "package:medislashapk/core/auth/auth_providers.dart";
import "package:medislashapk/core/constants/app_strings.dart";
import "package:medislashapk/core/network/connectivity_providers.dart";
import "package:medislashapk/core/routing/app_router.dart";
import "package:medislashapk/core/routing/route_paths.dart";
import "package:medislashapk/core/theme/app_theme.dart";
import "package:medislashapk/shared/widgets/design/ds.dart";
import "package:medislashapk/shared/widgets/design/ds_screen.dart";
import "package:medislashapk/shared/widgets/page_parts.dart";

/// Full areas show the list skeleton; small spots (or a [message]) a spinner.
final class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          if (message == null && box.hasBoundedHeight && box.maxHeight >= 380 && box.maxWidth >= 260) {
            return Semantics(
              label: 'Loading',
              child: ListShimmerLoader(itemCount: (box.maxHeight / 106).floor().clamp(1, 6), shrinkWrap: false),
            );
          }
          return Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.6, color: AppColors.primary)),
                    if (message != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        message!,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      );
}

final class ListShimmerLoader extends StatelessWidget {
  const ListShimmerLoader({
    super.key,
    this.itemCount = 6,
    this.grid = false,
    this.shrinkWrap = false,
  });

  final int itemCount;
  final bool grid;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    final physics = shrinkWrap
        ? const NeverScrollableScrollPhysics()
        : const AlwaysScrollableScrollPhysics();

    if (grid) {
      return GridView.builder(
        padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 8, AppSpacing.screen, AppSpacing.lg),
        physics: physics,
        shrinkWrap: shrinkWrap,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: AppSpacing.sm,
          crossAxisSpacing: AppSpacing.sm,
          childAspectRatio: 0.72,
        ),
        itemCount: itemCount,
        itemBuilder: (_, _) => SkeletonSweep(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: DecoratedBox(decoration: BoxDecoration(color: skeletonColor, borderRadius: BorderRadius.circular(18)))),
              const SizedBox(height: 10),
              const SkeletonLine(width: 0.8, height: 12),
              const SizedBox(height: 8),
              const SkeletonLine(width: 0.5),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: shrinkWrap ? EdgeInsets.zero : const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, 16),
      itemCount: itemCount,
      shrinkWrap: shrinkWrap,
      physics: physics,
      separatorBuilder: (_, _) => Divider(height: 1, thickness: 1, color: AppColors.border),
      itemBuilder: (_, _) => const SkeletonRow(),
    );
  }
}

/// Full areas show the message with the action in a bottom bar; short or
/// scrolling spots keep it inline.
Widget _stateLayout({required String title, String? message, required IconData icon, String? art, Widget? action}) =>
    LayoutBuilder(
      builder: (context, box) {
        final height = box.hasBoundedHeight ? box.maxHeight : box.minHeight;
        if (height >= 420) {
          final page = Column(
            children: [
              Expanded(child: StateBody(title: title, message: message, icon: icon, art: art)),
              if (action != null) DsBottomArea(child: action),
            ],
          );
          return box.hasBoundedHeight ? page : SizedBox(height: height, child: page);
        }
        final inline = DsMessage(
          title: title,
          message: message,
          icon: icon,
          art: art,
          child: action,
        );
        return Center(child: box.hasBoundedHeight ? SingleChildScrollView(child: inline) : inline);
      },
    );

final class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
    super.key,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
    this.icon = Icons.inbox_outlined,
    this.art,
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData icon;

  /// Clay illustration in `assets/design/`. Chosen from [icon] when not given.
  final String? art;

  String? get _art {
    if (art != null) return art;
    if (icon == Icons.inbox_outlined) return 'art_gp';
    if (icon == Icons.search || icon == Icons.search_off || icon == Icons.search_off_outlined) return 'art_eye';
    return null;
  }

  @override
  Widget build(BuildContext context) => _stateLayout(
        title: title,
        message: subtitle,
        icon: icon,
        art: _art,
        action: actionLabel != null && onAction != null ? DsButton(actionLabel!, onPressed: onAction) : null,
      );
}

final class ErrorStateView extends StatelessWidget {
  const ErrorStateView({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => _stateLayout(
        title: 'That did not work',
        message: message,
        icon: Icons.warning_amber_rounded,
        action: onRetry == null ? null : DsButton('Try again', onPressed: onRetry),
      );
}

final class MedislashScaffold extends StatelessWidget {
  const MedislashScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions,
    this.floatingActionButton,
    this.bottom,
    this.showBack = true,
    this.embedded = false,
    this.resizeToAvoidBottomInset = true,
  });

  final String title;
  final Widget body;
  final List<Widget>? actions;
  final Widget? floatingActionButton;
  final PreferredSizeWidget? bottom;
  final bool showBack;
  final bool embedded;
  final bool resizeToAvoidBottomInset;

  @override
  Widget build(BuildContext context) {
    final canPop = context.canPop();

    void handleBack() {
      if (canPop) {
        context.pop();
      } else {
        context.go(RoutePaths.home);
      }
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) handleBack();
      },
      child: Scaffold(
        resizeToAvoidBottomInset: resizeToAvoidBottomInset,
        backgroundColor: AppColors.background,
        appBar: embedded
            ? null
            : AppBar(
                title: Text(title, style: TextStyle(color: AppColors.textPrimary, fontSize: 17, fontWeight: FontWeight.w700)),
                centerTitle: true,
                backgroundColor: AppColors.primaryTint,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                scrolledUnderElevation: 0,
                actions: actions,
                bottom: bottom,
                automaticallyImplyLeading: false,
                leading: showBack
                    ? IconButton(
                        onPressed: handleBack,
                        icon: Icon(Icons.chevron_left_rounded, size: 32, color: AppColors.primary),
                        tooltip: 'Back',
                      )
                    : null,
              ),
        body: DsWash(child: embedded ? SafeArea(bottom: false, child: body) : body),
        floatingActionButton: floatingActionButton,
      ),
    );
  }
}

/// Global overlays: offline page and session-expired prompt.
final class AppExperienceWrapper extends ConsumerStatefulWidget {
  const AppExperienceWrapper({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AppExperienceWrapper> createState() => _AppExperienceWrapperState();
}

final class _AppExperienceWrapperState extends ConsumerState<AppExperienceWrapper> {
  /// The user stepped past the offline page to read what is already loaded.
  bool _browsing = false;
  bool _checking = false;

  Future<void> _retry() async {
    setState(() => _checking = true);
    var online = true;
    try {
      online = isOnline(await Connectivity().checkConnectivity());
    } catch (_) {
      // Let the stream decide.
    }
    if (!mounted) return;
    if (online) ref.invalidate(connectivityStreamProvider);
    setState(() => _checking = false);
  }

  @override
  Widget build(BuildContext context) {
    final connectivity = ref.watch(connectivityStreamProvider);
    final auth = ref.watch(authStateProvider);
    final online = connectivity.when<bool>(
      data: isOnline,
      error: (_, _) => true,
      loading: () => true,
    );
    if (online) _browsing = false;

    return Stack(
      children: [
        widget.child,
        if (!online && !_browsing)
          Positioned.fill(
            child: BlockSemantics(
              child: PageShell(
                routed: false,
                onBack: () => setState(() => _browsing = true),
                bottom: DsButton('Try again', loading: _checking, onPressed: _retry),
                body: const StateBody(
                  raised: true,
                  title: "You're offline",
                  message: 'Check your internet and try again.',
                  icon: Icons.wifi_rounded,
                ),
              ),
            ),
          ),
        if (!online && _browsing)
          Positioned(
            top: MediaQuery.paddingOf(context).top,
            left: 0,
            right: 0,
            child: Material(
              color: AppColors.navy,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Row(
                  children: [
                    const Icon(Icons.wifi_off_rounded, color: Colors.white, size: 18),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(AppStrings.offlineTitle, style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                    ),
                    TextButton(
                      onPressed: _retry,
                      child: const Text('Retry', style: TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (auth.sessionExpired)
          Positioned.fill(
            child: ColoredBox(
              color: Colors.black.withValues(alpha: 0.45),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: DsCard(
                    child: DsMessage(
                      title: 'Session expired',
                      message: 'Please sign in again to continue.',
                      icon: Icons.lock_outline_rounded,
                      child: DsButton(
                        'Sign in',
                        onPressed: () {
                          ref.read(authStateProvider.notifier).clearSessionExpiredFlag();
                          final router = ref.read(appRouterProvider);
                          // Open the sign-in screen once; never stack a second copy on top.
                          if (router.routerDelegate.currentConfiguration.uri.path != RoutePaths.login) {
                            router.push(RoutePaths.login);
                          }
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

String entityTitle(Map<String, dynamic> item, {List<String> keys = const ['title', 'name', 'f_name']}) {
  for (final key in keys) {
    final value = item[key];
    if (value != null && value.toString().trim().isNotEmpty) {
      if (key == 'f_name') {
        final ln = item['l_name']?.toString() ?? '';
        return '$value $ln'.trim();
      }
      return value.toString();
    }
  }
  return 'Item';
}

/// Mirrors website `getImageUrl` — relative API paths become `{origin}/public/storage/{path}`.
String resolveMediaUrl(String? raw) {
  final trimmed = (raw ?? '').trim();
  if (trimmed.isEmpty || trimmed == 'null' || trimmed == 'undefined') return '';
  if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
    if (trimmed.startsWith('http://')) return 'https://${trimmed.substring(7)}';
    return trimmed;
  }
  final path = trimmed.replaceFirst(RegExp(r'^/+'), '');
  // Derive origin from API base: https://api.medislash.in/api/v1 → https://api.medislash.in
  final api = normalizeApiBaseUrl(kApiBaseUrl);
  final origin = api
      .replaceFirst(RegExp(r'/api/v1/?$'), '')
      .replaceFirst(RegExp(r'/+$'), '');
  return '$origin/public/storage/$path';
}

String entityImageUrl(Map<String, dynamic> item) {
  final image = item['image'] ??
      item['profile_image'] ??
      item['logo_path'] ??
      item['logo'] ??
      item['organisation_logo_path'] ??
      item['banner'] ??
      item['thumbnail'];
  final primary = resolveMediaUrl(image?.toString());
  if (primary.isNotEmpty) return primary;
  final nested = item['organisation'] ?? item['org'];
  if (nested is Map) {
    return resolveMediaUrl(
      (nested['logo_path'] ?? nested['logo'] ?? nested['image'])?.toString(),
    );
  }
  return '';
}

double entityPrice(Map<String, dynamic> item) {
  for (final key in ['price', 'amount', 'mrp', 'selling_price', 'final_price']) {
    final value = item[key];
    if (value is num) return value.toDouble();
    if (value != null) {
      final parsed = double.tryParse(value.toString());
      if (parsed != null) return parsed;
    }
  }
  return 0;
}
