import 'package:flutter/material.dart';

import 'package:medislashapk/shared/widgets/design/ds.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';

/// What a member saves here: the largest benefit big, the rest under a rule.
final class SavingsHighlight extends StatelessWidget {
  const SavingsHighlight({super.key, required this.tiers, this.heading = 'Your MediSlash savings', this.upTo = false});

  /// Percent and what it is off, most important first.
  final List<(double, String)> tiers;
  final String heading;

  /// Branches differ, so the figures are the highest on offer.
  final bool upTo;

  static const _soft = Color(0xE6FFFFFF);
  static const _rule = Color(0x38FFFFFF);

  @override
  Widget build(BuildContext context) {
    if (tiers.isEmpty) return const SizedBox.shrink();
    final lead = tiers.first;
    final rest = tiers.skip(1).toList();
    String figure(double v) => '${formatPercent(v)}%';
    return Semantics(
      container: true,
      child: DsGradientPanel(
        radius: 24,
        padding: const EdgeInsets.fromLTRB(20, 17, 20, 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(heading, style: const TextStyle(color: _soft, fontSize: 12.5, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: 10, children: [
            Text('${upTo ? 'Up to ' : ''}${figure(lead.$1)}', style: const TextStyle(color: Colors.white, fontSize: 44, height: 1.08, fontWeight: FontWeight.w800, letterSpacing: -1.8)),
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Text('off ${lead.$2}', style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
            ),
          ]),
          if (rest.isNotEmpty) ...[
            const SizedBox(height: 14),
            const ColoredBox(color: _rule, child: SizedBox(height: 1, width: double.infinity)),
            const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(children: [
                for (final (i, t) in rest.indexed) ...[
                  if (i > 0) ...[const ColoredBox(color: _rule, child: SizedBox(width: 1)), const SizedBox(width: 18)],
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(figure(t.$1), style: const TextStyle(color: Colors.white, fontSize: 22, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -0.6)),
                      Text('off ${t.$2}', style: const TextStyle(color: _soft, fontSize: 12, fontWeight: FontWeight.w500)),
                    ]),
                  ),
                ],
              ]),
            ),
          ],
        ]),
      ),
    );
  }
}
