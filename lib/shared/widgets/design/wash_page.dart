import 'package:flutter/material.dart';

import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';

/// White screen with the soft blue wash, blue back chevron and optional bottom area.
final class WashPage extends StatelessWidget {
  const WashPage({super.key, this.title, this.onBack, this.children = const [], this.body, this.bottom, this.actions});

  final String? title;
  final VoidCallback? onBack;
  final List<Widget> children;

  /// Replaces the plain list when the screen owns its scrolling.
  final Widget? body;
  final Widget? bottom;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.background,
        body: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 440,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color.lerp(AppColors.primaryTint, AppColors.primary, AppColors.dark ? 0 : .08)!,
                      AppColors.primaryTint,
                      AppColors.background,
                    ],
                    stops: const [0, .36, 1],
                  ),
                ),
              ),
            ),
            Column(
              children: [
                SafeArea(
                  bottom: false,
                  child: SizedBox(
                    height: 52,
                    child: NavigationToolbar(
                      leading: onBack == null
                          ? null
                          : Padding(
                              padding: const EdgeInsets.only(left: 4),
                              child: IconButton(tooltip: 'Back', onPressed: onBack, icon: Icon(Icons.chevron_left_rounded, size: 32, color: AppColors.primary)),
                            ),
                      middle: title == null
                          ? null
                          : Semantics(header: true, child: Text(title!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textPrimary, fontSize: 17.5, fontWeight: FontWeight.w700, letterSpacing: -0.25))),
                      trailing: actions == null ? null : Row(mainAxisSize: MainAxisSize.min, children: [...actions!, const SizedBox(width: 6)]),
                    ),
                  ),
                ),
                Expanded(
                  child: MediaQuery.removePadding(
                    context: context,
                    removeTop: true,
                    child: body ??
                        ListView(
                          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: const EdgeInsets.fromLTRB(21, 0, 21, 28),
                          children: children,
                        ),
                  ),
                ),
                if (bottom != null) DsBottomArea(child: bottom!),
              ],
            ),
          ],
        ),
      );
}
