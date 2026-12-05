import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/shared/widgets/design/ds.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/shared/widgets/design/proto_icons.dart';

export 'package:medislashapk/shared/widgets/design/proto_icons.dart' show AcIcon, AcIcons;

/// Pieces shared by the account and records screens (design v1.0).

/// [DsScreen] for the account and records pages.
final class AcScreen extends StatelessWidget {
  const AcScreen({super.key, required this.title, this.children, this.body, this.actions, this.bottom, this.showBack = true, this.onRefresh});

  final String title;
  final List<Widget>? children;
  final Widget? body;
  final List<Widget>? actions;
  final Widget? bottom;
  final bool showBack;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) => DsScreen(title: title, actions: actions, showBack: showBack, onRefresh: onRefresh, bottom: bottom, body: body, children: children);
}

/// Small tinted tile of a grouped row. Even rows are green.
Widget acGroupTile(String path, int index) {
  final green = index.isOdd;
  return Container(
    width: 32,
    height: 32,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: green ? AppColors.secondaryTint : AppColors.primaryTint, borderRadius: BorderRadius.circular(14)),
    child: AcIcon(path, size: 18, color: green ? AppColors.success : AppColors.primary),
  );
}

/// Large tile of an open list row.
Widget acListTile(String path, int index) => Container(
      width: 46,
      height: 46,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: AppColors.surfaceSubtle, borderRadius: BorderRadius.circular(15)),
      child: AcIcon(path, size: 22, stroke: 1.6, color: index.isOdd ? AppColors.success : AppColors.primary),
    );

Widget acChevron([Color? color]) => AcIcon(AcIcons.chevron, size: 16, stroke: 2.4, color: color ?? AppColors.textMuted);

Widget acArrow() => AcIcon(AcIcons.arrow, size: 16, color: AppColors.disabled);

/// A [DsRow] with a prototype icon and chevron.
Widget acRow(String path, int index, String title, {String? subtitle, VoidCallback? onTap, Widget? trailing}) => DsRow(
      leading: acGroupTile(path, index),
      title: title,
      subtitle: subtitle,
      onTap: onTap,
      trailing: trailing ?? (onTap == null ? null : acChevron()),
    );

/// Label with its value at the right edge. [chevron] defaults to rows that can be tapped.
Widget acValueRow(String title, String value, {VoidCallback? onTap, bool? chevron}) => DsRow(
      title: title,
      onTap: onTap,
      // DsRow's own `value` stops short of the right edge, so the value rides in the trailing slot.
      trailing: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 200),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(child: Text(value, textAlign: TextAlign.right, style: TextStyle(color: AppColors.textMuted, fontSize: 14))),
          if (chevron ?? onTap != null) ...[const SizedBox(width: 8), acChevron()],
        ]),
      ),
    );

/// Centred single action inside its own card.
final class AcActionCard extends StatelessWidget {
  const AcActionCard(this.label, {super.key, required this.onTap, this.danger = false});

  final String label;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: DsCard(
          radius: 20,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(label, style: TextStyle(color: danger ? AppColors.error : AppColors.primary, fontSize: 15, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
        ),
      );
}

String acInitials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return 'M';
  final first = parts.first.characters.first;
  final last = parts.length > 1 ? parts.last.characters.first : '';
  return '$first$last'.toUpperCase();
}

/// Round initials (or photo) on the brand blue to green.
final class AcAvatar extends StatelessWidget {
  const AcAvatar({super.key, required this.name, this.imageUrl, this.size = 52});

  final String name;
  final String? imageUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final initials = Center(
      child: Text(acInitials(name), textScaler: TextScaler.noScaling, style: TextStyle(color: Colors.white, fontSize: size * 0.3, fontWeight: FontWeight.w800)),
    );
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2A7AC0), Color(0xFF47B995)]),
        ),
        child: (imageUrl ?? '').isEmpty
            ? initials
            : Image.network(imageUrl!, fit: BoxFit.cover, errorBuilder: (_, _, _) => initials),
      ),
    );
  }
}

/// Blue text button on the right of the header.
final class AcHeaderAction extends StatelessWidget {
  const AcHeaderAction(this.label, {super.key, required this.onTap, this.loading = false});

  final String label;
  final VoidCallback? onTap;
  final bool loading;

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: loading ? null : onTap,
        child: loading
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 90),
                child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.primary, fontSize: 16, fontWeight: FontWeight.w600)),
              ),
      );
}

/// Segmented control that may start with nothing chosen.
final class AcSegmented extends StatelessWidget {
  const AcSegmented({super.key, required this.segments, required this.value, required this.onChanged});

  final Map<String, String> segments;
  final String? value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => DsSegmented<String>(segments: segments, value: value, onChanged: onChanged);
}

/// Filled search box.
final class AcSearchField extends StatelessWidget {
  const AcSearchField({super.key, required this.hint, required this.onChanged, this.controller});

  final String hint;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(borderRadius: BorderRadius.circular(17), borderSide: BorderSide.none);
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: TextStyle(color: AppColors.textPrimary, fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: AppColors.textMuted, fontSize: 14),
        prefixIcon: Padding(padding: const EdgeInsets.fromLTRB(16, 0, 10, 0), child: AcIcon(AcIcons.search, size: 18, color: AppColors.textMuted)),
        prefixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 20),
        filled: true,
        fillColor: AppColors.surfaceSubtle,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        border: border,
        enabledBorder: border,
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(17), borderSide: BorderSide(color: AppColors.action, width: 1.5)),
      ),
    );
  }
}

/// Single choice from a bottom sheet.
Future<String?> acChoose(BuildContext context, {required String title, required Map<String, String> options, String? selected}) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.7),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, 16),
            children: [
              Text(title, style: TextStyle(color: AppColors.textPrimary, fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              DsGroup(children: [
                for (final e in options.entries) DsRow(title: e.value, selected: e.key == selected, onTap: () => Navigator.pop(ctx, e.key)),
              ]),
            ],
          ),
        ),
      ),
    );

void acToast(BuildContext context, String message) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message.replaceFirst('ApiException: ', ''))));

/// Shown on any account screen opened without a session.
final class AcLoginRequired extends StatelessWidget {
  const AcLoginRequired({super.key, required this.title, required this.redirect});

  final String title;
  final String redirect;

  @override
  Widget build(BuildContext context) => AcScreen(
        title: title,
        children: [
          const SizedBox(height: 90),
          DsMessage(title: 'Log in to continue', message: 'Your account details are shown after you log in.', icon: Icons.lock_outline_rounded),
          DsButton('Log in', onPressed: () => context.push('${RoutePaths.login}?redirect=${Uri.encodeComponent(redirect)}')),
        ],
      );
}

String acText(dynamic value) {
  final s = value?.toString().trim() ?? '';
  return s == 'null' ? '' : s;
}

DateTime? acDate(dynamic value) {
  final s = acText(value);
  return s.isEmpty ? null : DateTime.tryParse(s);
}

/// "4 Dec", with the year when it is not this year.
String acShortDate(dynamic value, {String pattern = 'd MMM'}) {
  final d = acDate(value);
  if (d == null) return acText(value);
  return DateFormat(d.year == DateTime.now().year ? pattern : '$pattern y').format(d);
}

String acDoctorName(String name) {
  final n = name.trim();
  if (n.isEmpty) return '';
  return n.toLowerCase().startsWith('dr') ? n : 'Dr. $n';
}

/// "+91 98480 22338" for a ten digit mobile.
String acPhone(dynamic isd, dynamic phone) {
  final p = acText(phone);
  if (p.isEmpty) return '';
  final code = acText(isd);
  final body = p.length == 10 ? '${p.substring(0, 5)} ${p.substring(5)}' : p;
  return code.isEmpty ? body : '${code.startsWith('+') ? code : '+$code'} $body';
}
