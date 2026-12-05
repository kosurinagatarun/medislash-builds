import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/shared/widgets/design/ds.dart';
import 'package:medislashapk/shared/widgets/design/proto_icons.dart';

/// Screen-level building blocks of MediSlash design v1.0. Every inner screen is made from these.

/// Soft blue wash at the top of a screen (the prototype's own wash picture).
final class DsWash extends StatelessWidget {
  const DsWash({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 340,
            child: ExcludeSemantics(
              child: Image.asset('assets/design/wash_b.webp', fit: BoxFit.fill, opacity: AlwaysStoppedAnimation(AppColors.dark ? 0.9 : 1)),
            ),
          ),
          Positioned.fill(child: child),
        ],
      );
}

/// Centred title of an inner screen.
Widget dsTitle(String title) => Semantics(
      header: true,
      child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textPrimary, fontSize: 17, fontWeight: FontWeight.w700, letterSpacing: -0.25)),
    );

/// Fill of the pale blue highlight cards (promo banners, latest reading, code box).
Color get dsPale => AppColors.dark ? AppColors.primaryTint : const Color(0xFFE5F0FB);

/// Blue chevron of an inner screen.
Widget dsBackButton(VoidCallback onPressed, {bool tooltip = true}) {
  final button = IconButton(tooltip: tooltip ? 'Back' : null, onPressed: onPressed, icon: AcIcon(AcIcons.back, size: 30, stroke: 2.2, color: AppColors.primary));
  return Padding(padding: const EdgeInsets.only(left: 6), child: tooltip ? button : Semantics(label: 'Back', child: button));
}

void dsGoBack(BuildContext context) => context.canPop() ? context.pop() : context.go(RoutePaths.home);

/// Inner screen: wash, blue chevron, centred title, optional sticky bottom area.
///
/// Pass [children] for a plain scrolling list, or [body] when the screen owns its scroll view.
/// [large] shows the title large and left aligned under the chevron.
final class DsScreen extends StatelessWidget {
  const DsScreen({
    super.key,
    required this.title,
    this.children,
    this.body,
    this.actions,
    this.bottom,
    this.onBack,
    this.showBack = true,
    this.large = false,
    this.subtitle,
    this.onRefresh,
    this.padding = const EdgeInsets.fromLTRB(AppSpacing.screen, 9, AppSpacing.screen, 28),
    this.controller,
  }) : assert(children != null || body != null);

  final String title;
  final List<Widget>? children;
  final Widget? body;
  final List<Widget>? actions;
  final Widget? bottom;
  final VoidCallback? onBack;
  final bool showBack;
  final bool large;
  final String? subtitle;
  final Future<void> Function()? onRefresh;
  final EdgeInsets padding;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    final back = onBack ?? () => dsGoBack(context);
    final heading = large
        ? <Widget>[
            Semantics(header: true, child: Text(title, style: TextStyle(color: AppColors.textPrimary, fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -0.8))),
            if (subtitle != null) Text(subtitle!, style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
            const SizedBox(height: 14),
          ]
        : const <Widget>[];
    Widget content = body ??
        ListView(
          controller: controller,
          physics: onRefresh == null ? null : const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: padding,
          children: [...heading, ...children!],
        );
    if (onRefresh != null) content = RefreshIndicator(color: AppColors.primary, onRefresh: onRefresh!, child: content);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: DsWash(
        child: Column(
          children: [
            SafeArea(
              bottom: false,
              child: SizedBox(
                height: 52,
                child: NavigationToolbar(
                  leading: showBack ? dsBackButton(back) : null,
                  middle: large ? null : dsTitle(title),
                  trailing: actions == null ? null : Row(mainAxisSize: MainAxisSize.min, children: [...actions!, const SizedBox(width: 6)]),
                ),
              ),
            ),
            Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: content)),
            if (bottom != null) DsBottomArea(child: bottom!),
          ],
        ),
      ),
    );
  }
}

/// White bar that holds a screen's main button.
final class DsBottomArea extends StatelessWidget {
  const DsBottomArea({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: AppShadows.soft,
        ),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 22),
          child: Padding(padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 13, AppSpacing.screen, 0), child: child),
        ),
      );
}

enum DsButtonKind { primary, success, danger, tonal }

/// Full-width main button with a trailing arrow.
final class DsButton extends StatelessWidget {
  const DsButton(this.label, {super.key, required this.onPressed, this.kind = DsButtonKind.primary, this.arrow = true, this.loading = false, this.icon});

  final String label;
  final VoidCallback? onPressed;
  final DsButtonKind kind;
  final bool arrow;
  final bool loading;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = switch (kind) {
      DsButtonKind.primary => (AppColors.action, Colors.white),
      DsButtonKind.success => (AppColors.successButton, Colors.white),
      DsButtonKind.danger => (AppColors.dark ? const Color(0xFFC4473F) : const Color(0xFFD9544B), Colors.white),
      DsButtonKind.tonal => (AppColors.primaryTint, AppColors.primary),
    };
    final lifted = !AppColors.dark && (kind == DsButtonKind.primary || kind == DsButtonKind.success) && onPressed != null;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(17),
        boxShadow: lifted ? [BoxShadow(color: colors.$1.withValues(alpha: 0.6), blurRadius: 22, spreadRadius: -14, offset: const Offset(0, 12))] : null,
      ),
      child: FilledButton(
        onPressed: loading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: colors.$1,
          foregroundColor: colors.$2,
          minimumSize: const Size(double.infinity, 52),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.standard,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
        ),
        child: loading
            ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: colors.$2))
            : Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
                if (icon != null) ...[Icon(icon, size: 19), const SizedBox(width: 8)],
                Flexible(child: Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, height: 1.25, fontWeight: FontWeight.w700, letterSpacing: -0.1))),
                if (arrow) ...[const SizedBox(width: 9), AcIcon(AcIcons.arrow, size: 17, stroke: 2.2, color: onPressed == null && !loading ? Colors.white70 : colors.$2)],
              ]),
      ),
    );
  }
}

/// Small muted label above a group.
final class DsLabel extends StatelessWidget {
  const DsLabel(this.text, {super.key, this.top = 16});

  final String text;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(2, top, 2, 7),
        child: Semantics(header: true, child: Text(text, style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, fontWeight: FontWeight.w600))),
      );
}

/// Muted footnote under a group.
final class DsFootnote extends StatelessWidget {
  const DsFootnote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
        child: Text(text, style: TextStyle(color: AppColors.textMuted, fontSize: 12, height: 1.4)),
      );
}

/// White card holding rows separated by hairlines.
final class DsGroup extends StatelessWidget {
  const DsGroup({super.key, required this.children, this.indent = 0});

  final List<Widget> children;
  final double indent;

  @override
  Widget build(BuildContext context) => DsCard(
        radius: 20,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0) Divider(height: 1, thickness: 1, indent: indent, color: AppColors.border),
              child,
            ],
          ],
        ),
      );
}

enum DsTone { blue, green, warn, danger, neutral }

({Color tint, Color ink}) dsTone(DsTone tone) => switch (tone) {
      DsTone.blue => (tint: AppColors.primaryTint, ink: AppColors.primary),
      DsTone.green => (tint: AppColors.secondaryTint, ink: AppColors.success),
      DsTone.warn => (tint: AppColors.tone(0xFFFFF3D9), ink: AppColors.warning),
      DsTone.danger => (tint: AppColors.tone(0xFFFDEBE9), ink: AppColors.error),
      DsTone.neutral => (tint: AppColors.surfaceSubtle, ink: AppColors.textMuted),
    };

/// Rounded square holding a row icon.
final class DsIconTile extends StatelessWidget {
  const DsIconTile(this.icon, {super.key, this.tone = DsTone.blue, this.size = 36});

  final IconData icon;
  final DsTone tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = dsTone(tone);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: c.tint, borderRadius: BorderRadius.circular(size * 0.44)),
      child: dsGlyph(icon, size: size * 0.56, color: c.ink),
    );
  }
}

/// Settings-style row, used inside [DsGroup].
final class DsRow extends StatelessWidget {
  const DsRow({super.key, required this.title, this.subtitle, this.icon, this.tone = DsTone.blue, this.leading, this.value, this.trailing, this.onTap, this.titleColor, this.selected});

  final String title;
  final String? subtitle;
  final IconData? icon;
  final DsTone tone;
  final Widget? leading;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? titleColor;

  /// Non-null turns the row into a choice with a tick.
  final bool? selected;

  @override
  Widget build(BuildContext context) => Semantics(
        selected: selected,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 50),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(children: [
                if (leading != null) ...[leading!, const SizedBox(width: 12)] else if (icon != null) ...[DsIconTile(icon!, tone: tone, size: 32), const SizedBox(width: 12)],
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(title, style: TextStyle(color: titleColor ?? AppColors.textPrimary, fontSize: 15, height: 1.45, fontWeight: FontWeight.w600)),
                    if (subtitle != null) Text(subtitle!, style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, height: 1.44)),
                  ]),
                ),
                if (value != null) ...[
                  const SizedBox(width: 10),
                  ConstrainedBox(constraints: const BoxConstraints(maxWidth: 180), child: Text(value!, textAlign: TextAlign.right, style: TextStyle(color: AppColors.textMuted, fontSize: 14))),
                ],
                if (trailing != null) ...[const SizedBox(width: 8), trailing!],
                if (selected != null)
                  SizedBox(width: 26, child: selected! ? Icon(Icons.check_rounded, size: 20, color: AppColors.primary) : null)
                else if (onTap != null && trailing == null) ...[
                  const SizedBox(width: 4),
                  AcIcon(AcIcons.chevron, size: 16, stroke: 2.4, color: AppColors.textMuted),
                ],
              ]),
            ),
          ),
        ),
      );
}

/// Open list row: large icon tile, hairline below, trailing arrow.
final class DsListRow extends StatelessWidget {
  const DsListRow({super.key, required this.title, this.subtitle, this.icon, this.tone = DsTone.blue, this.leading, this.trailing, this.onTap, this.divider = true});

  final String title;
  final String? subtitle;
  final IconData? icon;
  final DsTone tone;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool divider;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 13),
          decoration: BoxDecoration(border: divider ? Border(bottom: BorderSide(color: AppColors.border)) : null),
          child: Row(children: [
            if (leading != null) ...[leading!, const SizedBox(width: 14)] else if (icon != null) ...[
              Container(width: 46, height: 46, alignment: Alignment.center, decoration: BoxDecoration(color: AppColors.surfaceSubtle, borderRadius: BorderRadius.circular(15)), child: dsGlyph(icon!, size: 22, stroke: 1.6, color: dsTone(tone).ink)),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: TextStyle(color: AppColors.textPrimary, fontSize: 15.5, height: 1.42, fontWeight: FontWeight.w700, letterSpacing: -0.25)),
                if (subtitle != null) Text(subtitle!, style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, height: 1.44)),
              ]),
            ),
            const SizedBox(width: 8),
            trailing ?? (onTap == null ? const SizedBox.shrink() : AcIcon(AcIcons.arrow, size: 16, color: AppColors.disabled)),
          ]),
        ),
      );
}

/// "Label    input" row, used inside [DsGroup].
final class DsFieldRow extends StatelessWidget {
  const DsFieldRow(this.label, {super.key, this.controller, this.initialValue, this.hint, this.keyboardType, this.validator, this.onChanged, this.enabled = true, this.obscure = false, this.textCapitalization = TextCapitalization.none, this.maxLength});

  final String label;
  final TextEditingController? controller;
  final String? initialValue;
  final String? hint;
  final TextInputType? keyboardType;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;
  final bool enabled;
  final bool obscure;
  final TextCapitalization textCapitalization;
  final int? maxLength;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(children: [
          SizedBox(width: 96, child: ExcludeSemantics(child: Text(label, style: TextStyle(color: AppColors.textPrimary, fontSize: 14, fontWeight: FontWeight.w600)))),
          Expanded(
            child: Semantics(
              label: label,
              child: TextFormField(
                controller: controller,
                initialValue: initialValue,
                keyboardType: keyboardType,
                validator: validator,
                onChanged: onChanged,
                enabled: enabled,
                obscureText: obscure,
                textCapitalization: textCapitalization,
                maxLength: maxLength,
                style: TextStyle(color: enabled ? AppColors.textPrimary : AppColors.textMuted, fontSize: 15, height: 1.3),
                decoration: InputDecoration(
                  hintText: hint,
                  hintStyle: TextStyle(color: AppColors.textMuted, fontSize: 15),
                  counterText: '',
                  filled: false,
                  isDense: true,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),
          ),
        ]),
      );
}

/// Standalone filled input with a leading icon, white with a blue ring when focused.
InputDecoration dsInput({String? hint, IconData? icon, Widget? suffix}) => InputDecoration(
      hintText: hint,
      prefixIcon: icon == null ? null : Icon(icon, size: 19, color: AppColors.textMuted),
      suffixIcon: suffix,
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(17), borderSide: BorderSide(color: AppColors.border)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(17), borderSide: BorderSide(color: AppColors.border)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(17), borderSide: BorderSide(color: AppColors.action, width: 1.5)),
    );

/// Label and value pairs with an optional total line.
final class DsSummary extends StatelessWidget {
  const DsSummary(this.rows, {super.key, this.totalLabel, this.total});

  final List<(String, String)> rows;
  final String? totalLabel;
  final String? total;

  Widget _line(String a, String b, {bool strong = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(a, style: TextStyle(color: strong ? AppColors.textPrimary : AppColors.textMuted, fontSize: strong ? 17 : 14, height: 1.43, fontWeight: strong ? FontWeight.w800 : FontWeight.w400)),
          const SizedBox(width: 14),
          // A taken-off amount ("- ₹600") reads as a saving.
          Expanded(child: Text(b, textAlign: TextAlign.right, style: TextStyle(color: b.startsWith('- ₹') ? AppColors.success : AppColors.textPrimary, fontSize: strong ? 17 : 14, height: 1.43, fontWeight: strong ? FontWeight.w800 : (b.startsWith('- ₹') ? FontWeight.w700 : FontWeight.w400)))),
        ]),
      );

  @override
  Widget build(BuildContext context) => DsCard(
        radius: 20,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Column(children: [
          for (final r in rows) _line(r.$1, r.$2),
          if (totalLabel != null) ...[
            if (rows.isNotEmpty) Divider(height: 17, color: AppColors.border),
            _line(totalLabel!, total ?? '', strong: true),
          ],
        ]),
      );
}

/// Pale banner with a title, a line and clay art on the right.
final class DsPromo extends StatelessWidget {
  const DsPromo({super.key, required this.title, this.subtitle, this.art, this.actionLabel, this.onAction});

  final String title;
  final String? subtitle;

  /// File name in `assets/design/` without extension, e.g. `art_blood`.
  final String? art;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 92),
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: dsPale,
          boxShadow: AppShadows.soft,
        ),
        child: Row(children: [
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(color: AppColors.textPrimary, fontSize: 16.5, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -0.4)),
              if (subtitle != null) Padding(padding: const EdgeInsets.only(top: 3), child: Text(subtitle!, style: TextStyle(color: AppColors.dark ? AppColors.textMuted : const Color(0xFF475467), fontSize: 11.5, height: 1.45))),
              if (actionLabel != null)
                Padding(
                  padding: const EdgeInsets.only(top: 9),
                  child: FilledButton(
                    onPressed: onAction,
                    style: FilledButton.styleFrom(backgroundColor: AppColors.primaryTint, foregroundColor: AppColors.dark ? AppColors.primary : const Color(0xFF14598F), minimumSize: const Size(48, 30), fixedSize: const Size.fromHeight(30), padding: const EdgeInsets.symmetric(horizontal: 12), shape: const StadiumBorder(), tapTargetSize: MaterialTapTargetSize.shrinkWrap, visualDensity: VisualDensity.standard),
                    child: Text('$actionLabel  →', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                  ),
                ),
            ]),
          ),
          if (art != null) Image.asset('assets/design/$art.webp', width: 76, height: 74, fit: BoxFit.contain, excludeFromSemantics: true),
        ]),
      );
}

/// Full-strength blue panel with fine grain and white text.
final class DsGradientPanel extends StatelessWidget {
  const DsGradientPanel({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.radius = 22});

  final Widget child;
  final EdgeInsets padding;
  final double radius;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            color: Color(0xFF2076BC),
            image: DecorationImage(image: AssetImage('assets/design/gs_blue.webp'), fit: BoxFit.cover),
          ),
          child: Padding(
            padding: padding,
            child: DefaultTextStyle.merge(style: const TextStyle(color: Colors.white), child: SizedBox(width: double.infinity, child: child)),
          ),
        ),
      );
}

/// Row of equal figure tiles. Only show numbers that really exist.
final class DsStats extends StatelessWidget {
  const DsStats(this.items, {super.key});

  final List<(String value, String label)> items;

  @override
  Widget build(BuildContext context) => Row(children: [
        for (final (i, s) in items.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
              decoration: BoxDecoration(color: AppColors.surfaceSubtle, borderRadius: BorderRadius.circular(16)),
              child: Column(children: [
                FittedBox(fit: BoxFit.scaleDown, child: Text(s.$1, style: TextStyle(color: AppColors.textPrimary, fontSize: 16, height: 1.44, fontWeight: FontWeight.w700, letterSpacing: -0.4))),
                Text(s.$2, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textMuted, fontSize: 10.5, height: 1.3)),
              ]),
            ),
          ),
        ],
      ]);
}

/// Card of short ticked lines.
final class DsChecklist extends StatelessWidget {
  const DsChecklist(this.items, {super.key});

  final List<String> items;

  @override
  Widget build(BuildContext context) => DsCard(
        radius: 20,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Column(children: [
          for (final item in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(padding: const EdgeInsets.only(top: 1), child: AcIcon(AcIcons.check, size: 15, stroke: 2.6, color: AppColors.success)),
                const SizedBox(width: 10),
                Expanded(child: Text(item, style: TextStyle(color: AppColors.textPrimary, fontSize: 12.5, height: 1.44))),
              ]),
            ),
        ]),
      );
}

/// "What happens next" timeline. [current] is the highlighted step.
final class DsSteps extends StatelessWidget {
  const DsSteps(this.steps, {super.key, this.current = 0});

  final List<(String title, String subtitle)> steps;
  final int current;

  @override
  Widget build(BuildContext context) => DsCard(
        radius: 20,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(children: [
          for (final (i, s) in steps.indexed)
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Column(children: [
                  Container(
                    width: 13,
                    height: 13,
                    margin: const EdgeInsets.only(top: 3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < current ? AppColors.action : AppColors.surface,
                      border: Border.all(color: i <= current ? AppColors.action : AppColors.border, width: i == current ? 3 : 2),
                    ),
                  ),
                  if (i < steps.length - 1) Expanded(child: Container(width: 1.5, color: AppColors.border)),
                ]),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: i < steps.length - 1 ? 12 : 0),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.$1, style: TextStyle(color: AppColors.textPrimary, fontSize: 13.5, height: 1.45, fontWeight: FontWeight.w700)),
                      if (s.$2.isNotEmpty) Text(s.$2, style: TextStyle(color: AppColors.textMuted, fontSize: 11.5, height: 1.45)),
                    ]),
                  ),
                ),
              ]),
            ),
        ]),
      );
}

/// Small status pill.
final class DsTag extends StatelessWidget {
  const DsTag(this.text, {super.key, this.tone = DsTone.green});

  final String text;
  final DsTone tone;

  @override
  Widget build(BuildContext context) {
    final c = dsTone(tone);
    return DsPill(text, background: c.tint, foreground: c.ink);
  }
}

/// iOS segmented control. [value] may be null while nothing is chosen.
final class DsSegmented<T extends Object> extends StatelessWidget {
  const DsSegmented({super.key, required this.segments, required this.value, required this.onChanged});

  final Map<T, String> segments;
  final T? value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(color: AppColors.dark ? AppColors.surfaceSubtle : const Color(0xFFE7E9EF), borderRadius: BorderRadius.circular(11)),
        child: Row(children: [
          for (final e in segments.entries)
            Expanded(
              child: Semantics(
                button: true,
                selected: value == e.key,
                inMutuallyExclusiveGroup: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(e.key),
                  child: AnimatedContainer(
                    duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : AppMotion.fast,
                    constraints: const BoxConstraints(minHeight: 33),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
                    decoration: BoxDecoration(
                      color: value == e.key ? (AppColors.dark ? const Color(0xFF2C3650) : Colors.white) : Colors.transparent,
                      borderRadius: BorderRadius.circular(9),
                      boxShadow: value == e.key ? const [BoxShadow(color: Color(0x1F000000), blurRadius: 6, offset: Offset(0, 2))] : null,
                    ),
                    child: Text(e.value, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textPrimary, fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
                ),
              ),
            ),
        ]),
      );
}

/// Pill choices. [solid] fills the selected pill with blue.
final class DsChoice extends StatelessWidget {
  const DsChoice({super.key, required this.label, required this.selected, required this.onTap, this.solid = false, this.raised = false});

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final bool solid;

  /// White pill, for filters that sit on the grey card list.
  final bool raised;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? (solid ? AppColors.action : AppColors.primaryTint) : (raised ? AppColors.surface : AppColors.surfaceSubtle),
          elevation: raised && !selected && !AppColors.dark ? 1 : 0,
          shadowColor: const Color(0x33233C6E),
          shape: StadiumBorder(side: BorderSide(color: selected ? AppColors.action.withValues(alpha: solid ? 1 : 0.4) : Colors.transparent)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Text(label, style: TextStyle(color: selected ? (solid ? Colors.white : (AppColors.dark ? AppColors.primary : const Color(0xFF14598F))) : AppColors.textPrimary, fontSize: 13, height: 1.38, fontWeight: FontWeight.w600)),
            ),
          ),
        ),
      );
}

/// Horizontal row of day tiles.
final class DsDateStrip extends StatelessWidget {
  const DsDateStrip({super.key, required this.dates, required this.selected, required this.onSelected});

  final List<DateTime> dates;
  final DateTime? selected;
  final ValueChanged<DateTime>? onSelected;

  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 68 * MediaQuery.textScalerOf(context).scale(1),
        child: LayoutBuilder(builder: (context, box) => ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: dates.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, i) {
            final d = dates[i];
            final on = selected != null && d.year == selected!.year && d.month == selected!.month && d.day == selected!.day;
            return Semantics(
              button: true,
              selected: on,
              child: Material(
                color: on ? AppColors.action : AppColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: onSelected == null ? null : () => onSelected!(d),
                  child: SizedBox(
                    // Five days fill the row.
                    width: box.maxWidth.isFinite ? (box.maxWidth - 32) / 5 : 61,
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text(_days[d.weekday - 1], style: TextStyle(color: on ? Colors.white : AppColors.textMuted, fontSize: 11.5, fontWeight: FontWeight.w600)),
                      Text('${d.day}', style: TextStyle(color: on ? Colors.white : AppColors.textPrimary, fontSize: 21, height: 1.28, fontWeight: FontWeight.w800)),
                    ]),
                  ),
                ),
              ),
            );
          },
        )),
      );
}

/// Big round mark, title and message. Used for success, empty and blocking states.
final class DsMessage extends StatelessWidget {
  const DsMessage({super.key, required this.title, this.message, this.icon = Icons.check_rounded, this.art, this.child, this.danger = false});

  final String title;
  final String? message;
  final IconData icon;

  /// File name in `assets/design/` without extension; replaces the round mark.
  final String? art;
  final Widget? child;
  final bool danger;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (art != null)
            Image.asset('assets/design/$art.webp', width: 116, height: 116, fit: BoxFit.contain, excludeFromSemantics: true)
          else
            Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: danger ? const [Color(0xFFD92D20), Color(0xFFD92D20)] : const [Color(0xFF2A82CC), Color(0xFF3BB98A)],
                ),
              ),
              child: Center(child: dsGlyph(icon, size: 40, color: Colors.white, stroke: 1.8)),
            ),
          const SizedBox(height: 22),
          Text(title, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textPrimary, fontSize: 23, height: 1.15, fontWeight: FontWeight.w700, letterSpacing: -0.6)),
          if (message != null) ...[
            const SizedBox(height: 8),
            Text(message!, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textMuted, fontSize: 14, height: 1.45)),
          ],
          if (child != null) ...[const SizedBox(height: 18), child!],
        ]),
      );
}

/// Pale box with a large code, such as a token or collection code.
final class DsCodeBox extends StatelessWidget {
  const DsCodeBox({super.key, required this.label, required this.code, this.note});

  final String label;
  final String code;
  final String? note;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        decoration: BoxDecoration(color: dsPale, borderRadius: BorderRadius.circular(18)),
        child: Column(children: [
          Text(label, style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
          Text(code, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textPrimary, fontSize: 29, fontWeight: FontWeight.w700, letterSpacing: code.length <= 6 ? 8 : 2)),
          if (note != null) Text(note!, style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
        ]),
      );
}
