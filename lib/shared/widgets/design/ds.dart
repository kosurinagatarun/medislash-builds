import 'package:flutter/material.dart';

import 'package:medislashapk/core/theme/app_theme.dart';

/// Building blocks of MediSlash design v1.0.

/// "75" for 75.0000, "28.5" for 28.5500.
String formatPercent(num value) {
  final rounded = (value * 10).round() / 10;
  return rounded == rounded.roundToDouble() ? rounded.toStringAsFixed(0) : rounded.toStringAsFixed(1);
}

final class DsCard extends StatelessWidget {
  const DsCard({super.key, required this.child, this.onTap, this.padding = EdgeInsets.zero, this.radius = 22});

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: shape, boxShadow: AppShadows.soft),
      child: Material(
        color: AppColors.surface,
        borderRadius: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
  }
}

/// Round blue arrow used on catalogue cards. Decorative: the card is the button.
final class ArrowDot extends StatelessWidget {
  const ArrowDot({super.key, this.size = 32, this.color, this.iconColor = Colors.white});

  final double size;
  final Color? color;
  final Color iconColor;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: color ?? AppColors.action, shape: BoxShape.circle),
          child: Icon(Icons.chevron_right_rounded, color: iconColor, size: size * 0.66),
        ),
      );
}

final class DsPill extends StatelessWidget {
  const DsPill(this.text, {super.key, this.background, this.foreground});

  final String text;
  final Color? background;
  final Color? foreground;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: background ?? AppColors.secondaryTint,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          text,
          maxLines: 1,
          style: TextStyle(color: foreground ?? AppColors.success, fontSize: 11, height: 1.3, fontWeight: FontWeight.w700),
        ),
      );
}

final class DsSectionHeader extends StatelessWidget {
  const DsSectionHeader(this.title, {super.key, this.subtitle, this.actionLabel, this.onAction});

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
        // With a link and no subtitle the 48 high link sets the row height, so the padding shrinks to match.
        padding: actionLabel != null && subtitle == null ? const EdgeInsets.fromLTRB(AppSpacing.screen, 9, 10, 0) : const EdgeInsets.fromLTRB(AppSpacing.screen, 22, 10, 10),
        child: Row(
          crossAxisAlignment: subtitle == null ? CrossAxisAlignment.center : CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(title,
                        style: TextStyle(color: AppColors.textPrimary, fontSize: 17, fontWeight: FontWeight.w700, letterSpacing: -0.25)),
                  ),
                  if (subtitle != null) Text(subtitle!, style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                ],
              ),
            ),
            if (actionLabel != null)
              // Beside a subtitle the link sits on the subtitle's line.
              Transform.translate(
                offset: Offset(0, subtitle == null ? 0 : 13),
                child: TextButton(
                  onPressed: onAction,
                  style: TextButton.styleFrom(minimumSize: const Size(48, 32), padding: const EdgeInsets.symmetric(horizontal: 10)),
                  child: Text(actionLabel!, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                ),
              )
            else
              const SizedBox(width: 10),
          ],
        ),
      );
}

/// Four-per-row illustration tile (symptoms and care links).
final class ArtTile extends StatelessWidget {
  const ArtTile({super.key, required this.asset, required this.label, required this.onTap});

  final String asset;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 66,
                height: 66,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.primaryTint, borderRadius: BorderRadius.circular(20)),
                child: Image.asset(asset, width: 46, height: 46, fit: BoxFit.contain, excludeFromSemantics: true),
              ),
              const SizedBox(height: 6),
              ExcludeSemantics(
                child: Text(
                  label,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.textPrimary, fontSize: 11, height: 1.25, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      );
}

final class ArtTileGrid extends StatelessWidget {
  const ArtTileGrid({super.key, required this.tiles});

  final List<ArtTile> tiles;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Column(
          children: [
            for (var start = 0; start < tiles.length; start += 4)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = start; i < start + 4; i++)
                      Expanded(child: i < tiles.length ? tiles[i] : const SizedBox.shrink()),
                  ],
                ),
              ),
          ],
        ),
      );
}
