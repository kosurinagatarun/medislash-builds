import 'package:flutter/material.dart';

import 'package:medislashapk/core/theme/app_theme.dart';

enum CatalogViewMode { grid, map, list }

/// Grid + Map switcher (list removed for doctors/hospitals discovery).
final class CatalogViewModeSwitcher extends StatelessWidget {
  const CatalogViewModeSwitcher({
    super.key,
    required this.mode,
    required this.onChanged,
    this.showGrid = true,
    this.showList = false,
    this.showMap = true,
    this.compact = false,
  });

  final CatalogViewMode mode;
  final ValueChanged<CatalogViewMode> onChanged;
  final bool showGrid;
  final bool showList;
  final bool showMap;

  /// Icon-only segments for sitting beside a search field on one row.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final modes = <(CatalogViewMode, IconData, String)>[
      if (showGrid) (CatalogViewMode.grid, Icons.grid_view_rounded, 'Grid'),
      if (showList) (CatalogViewMode.list, Icons.view_agenda_outlined, 'List'),
      if (showMap) (CatalogViewMode.map, Icons.map_outlined, 'Map'),
    ];

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (m, icon, label) in modes)
            Padding(
              padding: const EdgeInsets.only(right: 2),
              child: _Segment(
                selected: mode == m,
                icon: icon,
                label: label,
                compact: compact,
                onTap: () => onChanged(m),
              ),
            ),
        ],
      ),
    );
  }
}

final class _Segment extends StatelessWidget {
  const _Segment({
    required this.selected,
    required this.icon,
    required this.label,
    required this.onTap,
    this.compact = false,
  });

  final bool selected;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: AppMotion.standard,
      curve: AppMotion.curve,
      decoration: BoxDecoration(
        color: selected ? AppColors.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 12, vertical: compact ? 8 : 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: compact ? 18 : 16, color: selected ? Colors.white : AppColors.textMuted),
                if (!compact) ...[
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: selected ? Colors.white : AppColors.textMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
