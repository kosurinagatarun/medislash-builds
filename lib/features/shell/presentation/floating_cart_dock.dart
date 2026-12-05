import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";

import "package:medislashapk/core/cart/cart_providers.dart";
import "package:medislashapk/core/routing/route_paths.dart";
import "package:medislashapk/core/theme/app_theme.dart";

/// Mirrors website `FloatingCartDock.jsx` for diagnostics cart.
final class FloatingCartDock extends ConsumerStatefulWidget {
  const FloatingCartDock({super.key});

  @override
  ConsumerState<FloatingCartDock> createState() => _FloatingCartDockState();
}

final class _FloatingCartDockState extends ConsumerState<FloatingCartDock> with SingleTickerProviderStateMixin {
  late final AnimationController _slideController;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _slideController = AnimationController(vsync: this, duration: AppMotion.standard);
    _slide = Tween<Offset>(begin: const Offset(0, 1.2), end: Offset.zero).animate(
      CurvedAnimation(parent: _slideController, curve: AppMotion.curve),
    );
  }

  @override
  void dispose() {
    _slideController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(diagnosticsCartProvider);
    final total = ref.watch(diagnosticsCartTotalProvider);
    final visible = cart.isNotEmpty;
    final location = GoRouterState.of(context).uri.path;
    final show = visible &&
        location.startsWith(RoutePaths.diagnostics) &&
        location != RoutePaths.diagnosticsCart &&
        !location.startsWith(RoutePaths.diagnosticsCheckout);

    if (show && !_slideController.isCompleted) {
      _slideController.forward();
    } else if (!show && _slideController.isCompleted) {
      _slideController.reverse();
    }

    if (!show && _slideController.value == 0) return const SizedBox.shrink();

    final labName = cart.isNotEmpty ? (cart.first.extra['labName']?.toString() ?? 'Diagnostic cart') : 'Diagnostic cart';

    return SlideTransition(
      position: _slide,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.xs),
        child: Material(
          elevation: 0,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          color: AppColors.surface,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.divider, width: 0.8),
              boxShadow: AppShadows.elevated,
            ),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 10),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                  child: Icon(Icons.biotech, color: AppColors.primary, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(labName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                      Text('${cart.length} item${cart.length == 1 ? '' : 's'} · ₹${total.toStringAsFixed(0)}', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Clear cart?'),
                        content: const Text('Remove all tests from your lab cart?'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Clear')),
                        ],
                      ),
                    );
                    if (ok == true) await ref.read(diagnosticsCartProvider.notifier).clear();
                  },
                ),
                FilledButton(
                  onPressed: () => context.push(RoutePaths.diagnosticsCart),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.accentGreen,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.pill)),
                  ),
                  child: const Text('View cart'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
