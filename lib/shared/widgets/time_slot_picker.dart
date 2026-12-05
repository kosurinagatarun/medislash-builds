import 'package:flutter/material.dart';

import 'package:medislashapk/core/theme/app_theme.dart';

/// Website-style time slot grid: morning/afternoon grouping optional via labels.
final class TimeSlotPicker extends StatelessWidget {
  const TimeSlotPicker({
    super.key,
    required this.slots,
    required this.selected,
    required this.onSelected,
    this.isUnavailable,
    this.emptyMessage = 'No slots available for this date',
  });

  final List<String> slots;
  final String? selected;
  final ValueChanged<String> onSelected;
  final bool Function(String slot)? isUnavailable;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    if (slots.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
        decoration: BoxDecoration(
          color: AppColors.surfaceMuted,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.divider),
        ),
        child: Column(
          children: [
            Icon(Icons.event_busy_outlined, size: 36, color: AppColors.textMuted.withValues(alpha: 0.55)),
            const SizedBox(height: 8),
            Text(emptyMessage, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textMuted)),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final crossAxisCount = width >= 300 ? 3 : 2;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: slots.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            mainAxisSpacing: 9,
            crossAxisSpacing: 9,
            mainAxisExtent: 44 * MediaQuery.textScalerOf(context).scale(1),
          ),
          itemBuilder: (context, index) {
            final slot = slots[index];
            final unavailable = isUnavailable?.call(slot) ?? false;
            final isSelected = selected == slot;
            return _SlotChip(
              label: slot,
              selected: isSelected,
              unavailable: unavailable,
              onTap: unavailable ? null : () => onSelected(slot),
            );
          },
        );
      },
    );
  }
}

final class _SlotChip extends StatelessWidget {
  const _SlotChip({
    required this.label,
    required this.selected,
    required this.unavailable,
    this.onTap,
  });

  final String label;
  final bool selected;
  final bool unavailable;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bg = unavailable
        ? AppColors.surfaceSubtle.withValues(alpha: 0.55)
        : selected
            ? AppColors.action
            : AppColors.surfaceSubtle;
    final fg = unavailable
        ? AppColors.disabled
        : selected
            ? Colors.white
            : AppColors.textPrimary;

    return AnimatedContainer(
      duration: AppMotion.fast,
      curve: AppMotion.curve,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              // The groups above already say morning, afternoon or evening.
              child: Text(
                label.replaceFirst(RegExp(r'\s*[AP]M$', caseSensitive: false), ''),
                semanticsLabel: label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg,
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                  height: 1.15,
                  decoration: unavailable ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
