import 'package:medislashapk/core/theme/app_theme.dart';
import "package:flutter/material.dart";
import "package:shimmer/shimmer.dart";

/// Native-feeling placeholder while documents load (no spinner chrome artifacts).
final class ShimmerWebLoader extends StatelessWidget {
  const ShimmerWebLoader({super.key, this.dense = false});

  final bool dense;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final baseColor = dense ? cs.surfaceContainerHighest : cs.surfaceContainerHighest;
    final hl = dense ? Colors.white.withValues(alpha: 0.06) : cs.onSurface.withValues(alpha: 0.05);

    return Shimmer.fromColors(
      period: const Duration(milliseconds: 1100),
      baseColor: baseColor,
      highlightColor: hl,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _bar(widthFactor: dense ? 0.45 : 0.62, height: dense ? 10 : 16),
            const SizedBox(height: 16),
            _bar(height: dense ? 6 : 8),
            const SizedBox(height: 12),
            _bar(height: dense ? 6 : 8, widthFactor: 0.9),
            const SizedBox(height: 12),
            _bar(height: dense ? 6 : 8, widthFactor: 0.78),
            if (!dense) ...[
              const SizedBox(height: 24),
              _bar(height: 120, radius: 12),
              const SizedBox(height: 24),
              _bar(height: 8),
              const SizedBox(height: 12),
              _bar(height: 8, widthFactor: 0.94),
              const SizedBox(height: 12),
              _bar(height: 8, widthFactor: 0.82),
            ],
          ],
        ),
      ),
    );
  }

  Widget _bar({
    double widthFactor = 1,
    double height = 14,
    double radius = 6,
  }) {
    return FractionallySizedBox(
      widthFactor: widthFactor,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: SizedBox(height: height),
      ),
    );
  }
}
