import "dart:async";

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";

import "package:medislashapk/core/auth/auth_providers.dart";
import "package:medislashapk/core/bootstrap/app_bootstrap.dart";
import "package:medislashapk/core/config/app_config.dart";
import "package:medislashapk/core/config/app_update.dart";
import "package:medislashapk/core/theme/app_theme.dart";
import "package:medislashapk/features/shell/presentation/animated_shell_bottom_bar.dart";
import "package:medislashapk/features/shell/presentation/floating_cart_dock.dart";
import "package:medislashapk/shared/widgets/map_warmup.dart";

/// Fixed bottom tabs, in the branch order of [app_router.dart].
/// Profile opens from the avatar on Home.
abstract final class ShellTabs {
  static const int home = 0;
  static const int doctors = 1;
  static const int map = 2;
  static const int labs = 3;
  static const int hospitals = 4;
  static const int count = 5;
}

final class MainShellScreen extends ConsumerStatefulWidget {
  const MainShellScreen({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<MainShellScreen> createState() => _MainShellScreenState();
}

final class _MainShellScreenState extends ConsumerState<MainShellScreen> {
  @override
  void initState() {
    super.initState();
    // No splash gate — warm session/city/config in the background.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      unawaited(ref.read(authStateProvider.notifier).bootstrap());
      unawaited(ref.read(appBootstrapProvider.future));
      try {
        await ref.read(appUpdateStatusProvider.future);
      } catch (_) {}
    });
  }

  @override
  Widget build(BuildContext context) {
    warmUpMaps(ref.watch(googleMapApiKeyProvider));
    const branchCount = ShellTabs.count;
    final current = widget.navigationShell.currentIndex.clamp(0, branchCount - 1);

    const items = <ShellNavItem>[
      ShellNavItem(label: 'Home', paths: ShellIcons.home),
      ShellNavItem(label: 'Doctors', paths: ShellIcons.doctors),
      ShellNavItem(label: 'Map', paths: ShellIcons.map),
      ShellNavItem(label: 'Labs', paths: ShellIcons.labs),
      ShellNavItem(label: 'Hospitals', paths: ShellIcons.hospitals),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          Expanded(child: widget.navigationShell),
          const FloatingCartDock(),
        ],
      ),
      bottomNavigationBar: AnimatedShellBottomBar(
        items: items,
        currentIndex: current,
        onTap: (index) {
          if (index < 0 || index >= branchCount) return;
          widget.navigationShell.goBranch(
            index,
            initialLocation: index == widget.navigationShell.currentIndex,
          );
        },
      ),
    );
  }
}
