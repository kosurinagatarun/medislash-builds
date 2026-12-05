import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shimmer/shimmer.dart';

import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/shared/widgets/design/ds.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/shared/widgets/design/proto_icons.dart';

/// Page pieces of design v1.0 used by the services, help and state screens:
/// white page with the blue wash, centred state messages and skeletons.

/// White round back button shown above a large title (and on the offline screen).
final class RoundBackButton extends StatelessWidget {
  const RoundBackButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Back',
        child: InkResponse(
          onTap: onPressed,
          radius: 28,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: AppColors.surface, shape: BoxShape.circle, boxShadow: AppShadows.soft),
                child: Center(child: AcIcon(AcIcons.back, size: 28, stroke: 2.2, color: AppColors.primary)),
              ),
            ),
          ),
        ),
      );
}

/// Inner page on a white background: blue wash, toolbar, body, optional bottom bar.
///
/// A null [title] with [showBack] shows the round back button.
final class PageShell extends StatelessWidget {
  const PageShell({
    super.key,
    this.title,
    required this.body,
    this.actions,
    this.bottom,
    this.showBack = true,
    this.toolbar = true,
    this.onBack,
    this.routed = true,
  });

  final String? title;
  final Widget body;
  final List<Widget>? actions;
  final Widget? bottom;
  final bool showBack;

  /// False leaves out the toolbar row altogether.
  final bool toolbar;
  final VoidCallback? onBack;

  /// False for pages drawn above the navigator (no route, no tooltips).
  final bool routed;

  @override
  Widget build(BuildContext context) {
    final router = routed ? GoRouter.maybeOf(context) : null;
    final canPop = router?.canPop() ?? Navigator.maybeOf(context)?.canPop() ?? false;
    final back = onBack ?? () => canPop ? Navigator.of(context).maybePop() : router?.go(RoutePaths.home);

    final page = Scaffold(
      backgroundColor: AppColors.background,
      body: DsWash(
        child: Column(
          children: [
            SafeArea(
              bottom: false,
              child: toolbar
                  ? SizedBox(
                      height: 52,
                      child: NavigationToolbar(
                        leading: !showBack
                            ? null
                            : title == null
                                ? Padding(padding: const EdgeInsets.only(left: 17), child: RoundBackButton(onPressed: back))
                                : dsBackButton(back, tooltip: routed),
                        middle: title == null ? null : dsTitle(title!),
                        trailing: actions == null ? null : Row(mainAxisSize: MainAxisSize.min, children: [...actions!, const SizedBox(width: 6)]),
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
            Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: bottom == null ? SafeArea(top: false, child: body) : body)),
            if (bottom != null) DsBottomArea(child: bottom!),
          ],
        ),
      ),
    );
    if (router == null) return page;
    return PopScope(
      canPop: canPop && onBack == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) back();
      },
      child: page,
    );
  }
}

/// Clay illustration with the soft shadow under it.
final class ClayArt extends StatelessWidget {
  const ClayArt(this.name, {super.key, this.size = 160});

  /// File name in `assets/design/` without extension.
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                bottom: size * 0.08,
                child: Container(
                  width: size * 0.62,
                  height: size * 0.2,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(size),
                    boxShadow: const [BoxShadow(color: Color(0x2E233C6E), blurRadius: 30, spreadRadius: 2, offset: Offset(0, 10))],
                  ),
                ),
              ),
              Image.asset('assets/design/$name.webp', width: size, height: size, fit: BoxFit.contain),
            ],
          ),
        ),
      );
}

/// Centred mark or art, title and line, placed a little above the middle.
final class StateBody extends StatelessWidget {
  const StateBody({super.key, required this.title, this.message, this.icon = Icons.check_rounded, this.mark, this.art, this.child, this.raised = false});

  final String title;
  final String? message;
  final IconData icon;

  /// Replaces the round mark.
  final Widget? mark;

  /// Clay illustration in place of the round mark.
  final String? art;
  final Widget? child;

  /// Sits higher, for pages without a title.
  final bool raised;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final height = box.hasBoundedHeight ? box.maxHeight : box.minHeight;
          // Distance from the toolbar in the design, less on short screens.
          final gap = raised
              ? math.min(123.0, height * 0.19)
              : math.min(art != null ? 170.0 : 173.0, height * 0.27);
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(32, gap, 32, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: mark ?? (art != null ? ClayArt(art!, size: 150) : GradientMark(icon))),
                SizedBox(height: art != null ? 8 : 22),
                Text(title, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textPrimary, fontSize: 23, height: 1.25, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
                if (message != null) ...[
                  const SizedBox(height: 8),
                  Text(message!, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textMuted, fontSize: 14, height: 1.45)),
                ],
                if (child != null) ...[const SizedBox(height: 18), Center(child: child)],
              ],
            ),
          );
        },
      );
}

/// Round blue-to-green mark of a state page.
final class GradientMark extends StatelessWidget {
  const GradientMark(this.icon, {super.key, this.child});

  final IconData? icon;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Container(
        width: 90,
        height: 90,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2A82CC), Color(0xFF3BB98A)]),
        ),
        child: child ?? (icon == null ? null : dsGlyph(icon!, size: 40, color: Colors.white, stroke: 1.8)),
      );
}

/// "Request sent" style page: blue-green mark, short line and a Done button.
final class SentPage extends StatelessWidget {
  const SentPage({
    super.key,
    required this.pageTitle,
    required this.title,
    required this.message,
    required this.buttonLabel,
    required this.onPressed,
    this.buttonKind = DsButtonKind.success,
    this.icon = Icons.check_rounded,
    this.mark,
    this.reference,
  });

  final String pageTitle;
  final String title;
  final String message;
  final String buttonLabel;
  final VoidCallback onPressed;
  final DsButtonKind buttonKind;
  final IconData icon;
  final Widget? mark;

  /// Request number returned by the server.
  final String? reference;

  @override
  Widget build(BuildContext context) => PageShell(
        title: pageTitle,
        bottom: DsButton(buttonLabel, kind: buttonKind, onPressed: onPressed),
        body: StateBody(
          title: title,
          message: message,
          icon: icon,
          mark: mark,
          child: reference == null ? null : Text('Reference #$reference', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
        ),
      );
}

/// Soft sweep over skeleton blocks; still when motion is reduced.
final class SkeletonSweep extends StatelessWidget {
  const SkeletonSweep({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) return child;
    return Shimmer.fromColors(
      baseColor: skeletonColor,
      highlightColor: Color.lerp(skeletonColor, AppColors.surface, 0.65)!,
      period: const Duration(milliseconds: 1500),
      child: child,
    );
  }
}

Color get skeletonColor => Color.lerp(AppColors.surfaceSubtle, AppColors.border, 0.55)!;

/// One skeleton line. [width] is a share of the available width.
final class SkeletonLine extends StatelessWidget {
  const SkeletonLine({super.key, this.width = 1, this.height = 11});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: width,
        child: Container(height: height, decoration: BoxDecoration(color: skeletonColor, borderRadius: BorderRadius.circular(height))),
      );
}

/// Skeleton of a list row: photo square and three lines.
final class SkeletonRow extends StatelessWidget {
  const SkeletonRow({super.key});

  @override
  Widget build(BuildContext context) => SkeletonSweep(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 13),
          child: Row(
            children: [
              Container(width: 64, height: 72, decoration: BoxDecoration(color: skeletonColor, borderRadius: BorderRadius.circular(17))),
              const SizedBox(width: 15),
              const Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SkeletonLine(width: 0.78, height: 13),
                    SizedBox(height: 11),
                    SkeletonLine(width: 1),
                    SizedBox(height: 11),
                    SkeletonLine(width: 0.45),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

/// Filled input of the request forms: grey at rest, white with a blue ring when focused.
InputDecoration softInput({String? hint, IconData? icon, Widget? suffix}) {
  OutlineInputBorder ring(Color c, [double w = 1.5]) => OutlineInputBorder(borderRadius: BorderRadius.circular(17), borderSide: BorderSide(color: c, width: w));
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: AppColors.textMuted, fontSize: 13.5),
    prefixIcon: icon == null ? null : Icon(icon, size: 19, color: AppColors.textMuted),
    suffixIcon: suffix,
    filled: true,
    fillColor: WidgetStateColor.resolveWith((s) => s.contains(WidgetState.focused) ? AppColors.surface : AppColors.surfaceSubtle),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
    border: ring(Colors.transparent),
    enabledBorder: ring(Colors.transparent),
    focusedBorder: ring(AppColors.action),
  );
}

/// Labelled [softInput] field.
final class SoftField extends StatelessWidget {
  const SoftField({
    super.key,
    this.label,
    required this.controller,
    this.hint,
    this.icon,
    this.keyboardType,
    this.minLines = 1,
    this.maxLines = 1,
    this.focusNode,
    this.semanticsLabel,
    this.textCapitalization = TextCapitalization.sentences,
  });

  final String? label;
  final TextEditingController controller;
  final String? hint;
  final IconData? icon;
  final TextInputType? keyboardType;
  final int minLines;
  final int maxLines;
  final FocusNode? focusNode;
  final String? semanticsLabel;
  final TextCapitalization textCapitalization;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (label != null) ExcludeSemantics(child: DsLabel(label!)),
          Semantics(
            label: semanticsLabel ?? label,
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              keyboardType: keyboardType,
              textCapitalization: textCapitalization,
              minLines: minLines,
              maxLines: maxLines,
              style: TextStyle(color: AppColors.textPrimary, fontSize: 13.5),
              decoration: softInput(hint: hint, icon: icon),
            ),
          ),
        ],
      );
}

/// Large white writing card.
final class TextAreaCard extends StatelessWidget {
  const TextAreaCard({super.key, required this.controller, required this.hint, this.lines = 5, this.focusNode});

  final TextEditingController controller;
  final String hint;
  final int lines;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) => DsCard(
        radius: 20,
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          minLines: lines,
          maxLines: lines + 3,
          textCapitalization: TextCapitalization.sentences,
          style: TextStyle(color: AppColors.textPrimary, fontSize: 14, height: 1.45),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: AppColors.textMuted, fontSize: 14),
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            contentPadding: const EdgeInsets.all(15),
          ),
        ),
      );
}

/// Required agreement line above a submit button.
final class ConsentRow extends StatelessWidget {
  const ConsentRow({super.key, required this.value, required this.onChanged, required this.text});

  final bool value;
  final ValueChanged<bool> onChanged;
  final String text;

  @override
  Widget build(BuildContext context) => DsCard(
        radius: 20,
        child: CheckboxListTile(
          value: value,
          onChanged: (v) => onChanged(v ?? false),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          side: BorderSide(color: AppColors.textMuted, width: 1.5),
          title: Text(text, style: TextStyle(color: AppColors.textPrimary, fontSize: 12.5, height: 1.4, fontWeight: FontWeight.w400)),
        ),
      );
}

/// Pale blue "add files" card.
final class AttachCard extends StatelessWidget {
  const AttachCard({super.key, required this.title, required this.subtitle, required this.onTap});

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: Material(
          color: AppColors.primaryTint,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(color: AppColors.surfaceSubtle, borderRadius: BorderRadius.circular(14)),
                    child: Icon(Icons.add_rounded, size: 22, color: AppColors.textPrimary),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: TextStyle(color: AppColors.textPrimary, fontSize: 14.5, fontWeight: FontWeight.w700)),
                        Text(subtitle, style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

/// Chosen files with a remove button each.
final class FileList extends StatelessWidget {
  const FileList({super.key, required this.names, required this.onRemove});

  final List<String> names;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: DsGroup(
          children: [
            for (final (i, name) in names.indexed)
              DsRow(
                icon: Icons.insert_drive_file_outlined,
                title: name,
                trailing: IconButton(tooltip: 'Remove file', onPressed: () => onRemove(i), icon: Icon(Icons.close_rounded, size: 18, color: AppColors.textMuted)),
              ),
          ],
        ),
      );
}

/// "+918790406635" as "+91 87904 06635"; other formats unchanged.
String displayPhone(String raw) {
  final digits = raw.replaceAll(RegExp(r'[^\d]'), '');
  if (digits.length == 12 && digits.startsWith('91') && raw.trim().startsWith('+')) {
    return '+91 ${digits.substring(2, 7)} ${digits.substring(7)}';
  }
  return raw.trim();
}
