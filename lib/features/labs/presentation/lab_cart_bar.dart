import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:medislashapk/core/cart/cart_providers.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/labs/data/lab_coupon.dart' show rupees;

/// "Aarthi Scans · 2 items · ₹780 · View cart": one lab's cart, shown under the lab screens like a food-delivery cart bar.
final class LabCartBar extends ConsumerWidget {
  const LabCartBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(diagnosticsCartProvider);
    if (cart.isEmpty) return const SizedBox.shrink();
    final total = ref.watch(diagnosticsCartTotalProvider);
    final lab = diagnosticsCartLabName(cart);
    final count = cart.fold<int>(0, (n, e) => n + e.quantity);
    return Material(
      color: AppColors.primary,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => context.push(RoutePaths.diagnosticsCart),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
          child: Row(children: [
            const Icon(Icons.shopping_bag_outlined, color: Colors.white, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(lab.isEmpty ? 'Your lab cart' : lab, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w800)),
                Text('$count item${count == 1 ? '' : 's'} · ${rupees(total)}', style: const TextStyle(color: Color(0xE6FFFFFF), fontSize: 12.5)),
              ]),
            ),
            const Text('View cart', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800)),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right_rounded, color: Colors.white),
          ]),
        ),
      ),
    );
  }
}
