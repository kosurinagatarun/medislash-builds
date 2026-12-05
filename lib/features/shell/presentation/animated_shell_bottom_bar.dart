import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:flutter_svg/flutter_svg.dart";

import "package:medislashapk/core/theme/app_theme.dart";

/// A tab: its label and the prototype's 24 x 24 outline icon (SVG path data).
final class ShellNavItem {
  const ShellNavItem({required this.label, required this.paths});

  final String label;
  final List<String> paths;
}

abstract final class ShellIcons {
  static const home = ["M4 11l8-6.5 8 6.5v9H4z", "M10 20v-5h4v5"];
  static const doctors = ["M6 4v5a4.5 4.5 0 009 0V4M10.5 13.5v2a4 4 0 008 0v-1.5M18.5 9.5a2.2 2.2 0 100 4.5 2.2 2.2 0 000-4.5z"];
  static const map = ["M9 4L3.5 6.2v13.6L9 17.6l6 2.4 5.5-2.2V4.2L15 6.4 9 4zM9 4v13.6M15 6.4V20"];
  static const labs = ["M9.5 3.5h5M10.5 3.5v6L5.5 18a1.8 1.8 0 001.6 2.7h9.8a1.8 1.8 0 001.6-2.7l-5-8.5v-6M8 14.5h8"];
  static const hospitals = ["M5 21V6a2 2 0 012-2h10a2 2 0 012 2v15M3 21h18M12 7.5v5M9.5 10h5M10 21v-4h4v4"];
}

/// Outline when idle; blue and lightly filled when active.
String _svg(List<String> paths, bool active) {
  final fill = active ? 'fill="#000" fill-opacity=".14"' : 'fill="none"';
  final width = active ? "2" : "1.7";
  return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" stroke="#000" stroke-width="$width" '
      'stroke-linecap="round" stroke-linejoin="round">${paths.map((d) => '<path d="$d" $fill/>').join()}</svg>';
}

/// Flat bar with a hairline top; every tab labelled, the current one in blue.
final class AnimatedShellBottomBar extends StatelessWidget {
  const AnimatedShellBottomBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
  });

  final List<ShellNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Material(
      color: AppColors.surface,
      child: DecoratedBox(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.border))),
        child: Padding(
          padding: EdgeInsets.only(bottom: bottom),
          child: SizedBox(
            height: 62,
            child: Row(
              children: [
                for (var i = 0; i < items.length; i++)
                  Expanded(
                    child: _ShellNavTab(
                      item: items[i],
                      selected: i == currentIndex,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onTap(i);
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final class _ShellNavTab extends StatelessWidget {
  const _ShellNavTab({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final ShellNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? (AppColors.dark ? AppColors.primary : const Color(0xFF1565AE))
        : (AppColors.dark ? AppColors.textMuted : const Color(0xFF6F7A91));
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkResponse(
        onTap: onTap,
        containedInkWell: true,
        highlightShape: BoxShape.rectangle,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SvgPicture.string(
              _svg(item.paths, selected),
              width: 23,
              height: 23,
              colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
            ),
            const SizedBox(height: 4),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
              style: TextStyle(
                color: color,
                fontSize: 11,
                height: 1.2,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
