import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/core/config/app_config.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/shared/widgets/design/proto_icons.dart';
import 'package:medislashapk/shared/widgets/design/ds.dart';

/// Parts shared by the hospital and lab screens of design v1.0.

/// Grey fill that still reads on the pale screen background.
Color get quietFill => AppColors.dark ? AppColors.surfaceSubtle : const Color(0xFFEEF1F8);

/// "₹1,499".
String inr(num value) => '₹${NumberFormat.decimalPattern('en_IN').format(value.round())}';

/// Right-aligned grey value at the end of a row.
final class RowValue extends StatelessWidget {
  const RowValue(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 170),
        child: Text(text, textAlign: TextAlign.right, style: TextStyle(color: AppColors.textMuted, fontSize: 14)),
      );
}

/// Large screen title used on the Labs and Hospitals tabs.
final class TabTitle extends StatelessWidget {
  const TabTitle({super.key, required this.title, required this.subtitle, this.onSubtitleTap, this.trailing});

  final String title;
  final String subtitle;
  final VoidCallback? onSubtitleTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 11, bottom: 12),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Semantics(header: true, child: Text(title, style: TextStyle(color: AppColors.textPrimary, fontSize: 25, height: 1.12, fontWeight: FontWeight.w700, letterSpacing: -0.6))),
              Semantics(
                button: onSubtitleTap != null,
                child: InkWell(
                  onTap: onSubtitleTap,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Flexible(child: Text(subtitle, style: TextStyle(color: AppColors.textMuted, fontSize: 14, height: 1.43))),
                    if (onSubtitleTap != null) Icon(Icons.expand_more_rounded, size: 17, color: AppColors.textMuted),
                  ]),
                ),
              ),
            ]),
          ),
          if (trailing != null) trailing!,
        ]),
      );
}

/// White search box with an optional square button beside it.
final class SearchBox extends StatelessWidget {
  const SearchBox({super.key, required this.controller, required this.hint, this.onChanged, this.onSubmitted, this.buttonIcon, this.buttonLabel, this.onButton, this.flat = false, this.badge = false, this.slim = false});

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final IconData? buttonIcon;
  final String? buttonLabel;
  final VoidCallback? onButton;

  /// Grey fill without shadow, used inside inner screens.
  final bool flat;

  /// Short search bar used at the top of a price list.
  final bool slim;

  /// Dot on the button while a filter is active.
  final bool badge;

  @override
  Widget build(BuildContext context) {
    final decoration = BoxDecoration(borderRadius: BorderRadius.circular(17), boxShadow: flat ? null : AppShadows.soft);
    final field = DecoratedBox(
      decoration: decoration,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        textInputAction: TextInputAction.search,
        style: TextStyle(color: AppColors.textPrimary, fontSize: 14),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: AppColors.textMuted, fontSize: 14),
          prefixIcon: Padding(padding: const EdgeInsets.fromLTRB(16, 0, 10, 0), child: AcIcon(AcIcons.search, size: 17, color: AppColors.textMuted)),
          prefixIconConstraints: const BoxConstraints(minWidth: 43, minHeight: 20),
          filled: true,
          fillColor: slim && !AppColors.dark ? const Color(0xFFEEF0F4) : (flat ? AppColors.surfaceSubtle : AppColors.surface),
          isDense: true,
          contentPadding: EdgeInsets.symmetric(vertical: slim ? 10 : 15),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(17), borderSide: BorderSide.none),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(17), borderSide: BorderSide.none),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(17), borderSide: BorderSide(color: AppColors.action, width: 1.5)),
        ),
      ),
    );
    if (buttonIcon == null) return field;
    return Row(children: [
      Expanded(child: field),
      const SizedBox(width: 9),
      Semantics(
        button: true,
        label: buttonLabel,
        child: DsCard(
          radius: 15,
          onTap: onButton,
          child: SizedBox(
            width: 50,
            height: 50,
            child: Stack(alignment: Alignment.center, children: [
              dsGlyph(buttonIcon!, size: 20, color: AppColors.primary),
              if (badge) Positioned(top: 11, right: 11, child: CircleAvatar(radius: 4, backgroundColor: AppColors.action)),
            ]),
          ),
        ),
      ),
    ]);
  }
}

/// Sideways scrolling pill filters.
final class ChipStrip extends StatelessWidget {
  const ChipStrip({super.key, required this.labels, required this.selected, required this.onTap, this.raised = false});

  final List<String> labels;
  final String selected;
  final ValueChanged<String> onTap;
  final bool raised;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: Row(children: [
          for (final l in labels) Padding(padding: const EdgeInsets.only(right: 8), child: DsChoice(label: l, raised: raised, selected: l == selected, onTap: () => onTap(l))),
        ]),
      );
}

final class PlaceLine extends StatelessWidget {
  const PlaceLine(this.text, {super.key, this.icon = Icons.location_on_outlined});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(children: [
          dsGlyph(icon, size: 13, color: AppColors.textMuted),
          const SizedBox(width: 4),
          Expanded(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textMuted, fontSize: 12))),
        ]),
      );
}

/// Pill with a large figure: "75% off on packages".
final class SavingPill extends StatelessWidget {
  const SavingPill({super.key, required this.percent, required this.text, this.background});

  final double percent;
  final String text;
  final Color? background;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(color: background ?? AppColors.secondaryTint, borderRadius: BorderRadius.circular(999)),
        child: Text.rich(
          TextSpan(children: [
            TextSpan(text: '${formatPercent(percent)}%', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
            TextSpan(text: ' $text', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
          ]),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: AppColors.success, height: 1.3),
        ),
      );
}

/// "Add" / "Added" pill.
final class AddChip extends StatelessWidget {
  const AddChip({super.key, required this.added, required this.onTap, this.name = '', this.label, this.link = false});

  final bool added;
  final VoidCallback onTap;
  final String name;
  final String? label;

  /// Blue "Add" used inside price lists.
  final bool link;

  @override
  Widget build(BuildContext context) {
    final deep = AppColors.dark ? AppColors.primary : const Color(0xFF14598F);
    final text = label ?? (added ? 'Added' : 'Add');
    return Semantics(
      button: true,
      selected: added,
      label: added ? 'Remove $name from cart' : 'Add $name to cart',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: added ? AppColors.primaryTint : quietFill,
        shape: StadiumBorder(side: BorderSide(color: added ? AppColors.action.withValues(alpha: 0.35) : Colors.transparent)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Container(
            constraints: BoxConstraints(minWidth: 56, minHeight: link ? 32 : 36),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            child: Center(widthFactor: 1, heightFactor: 1, child: Text(text, style: TextStyle(color: added ? deep : (link ? AppColors.primary : AppColors.textPrimary), fontSize: 13, fontWeight: link ? FontWeight.w800 : FontWeight.w600))),
          ),
        ),
      ),
    );
  }
}

/// Square grey tile with a coloured outline icon, for open list rows.
final class QuietTile extends StatelessWidget {
  const QuietTile(this.icon, {super.key, this.green = false, this.muted = false});

  final IconData icon;
  final bool green;
  final bool muted;

  @override
  Widget build(BuildContext context) => Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(color: AppColors.surfaceSubtle, borderRadius: BorderRadius.circular(15)),
        alignment: Alignment.center,
        child: dsGlyph(icon, size: 22, stroke: 1.6, color: muted ? AppColors.textMuted : (green ? AppColors.success : AppColors.primary)),
      );
}

/// A real map of one place. The drawn streets show only while it loads, when
/// offline or when there is nothing to locate.
final class MapPreview extends ConsumerWidget {
  const MapPreview({super.key, required this.onTap, this.lat, this.lng, this.query = '', this.icon = Icons.location_on_outlined, this.height = 164});

  final VoidCallback onTap;
  final Object? lat;
  final Object? lng;

  /// Address used when there are no coordinates.
  final String query;
  final IconData icon;
  final double height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = ref.watch(googleMapApiKeyProvider);
    final streets = CustomPaint(painter: _Streets(AppColors.dark ? const Color(0xFF26354A) : Colors.white), child: const SizedBox.expand());
    return Semantics(
      button: true,
      label: 'Open directions',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Material(
          color: AppColors.dark ? const Color(0xFF182433) : const Color(0xFFEAF1EF),
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: height,
              width: double.infinity,
              child: LayoutBuilder(builder: (context, box) {
                final url = staticMapUrl(apiKey: key, lat: lat, lng: lng, query: query, width: box.maxWidth, height: height, dark: AppColors.dark);
                return Stack(fit: StackFit.expand, children: [
                  if (url == null)
                    streets
                  else
                    CachedNetworkImage(
                      imageUrl: url,
                      httpHeaders: const {'Referer': 'https://mobileapp.medislash.in/'},
                      fit: BoxFit.cover,
                      placeholder: (_, _) => streets,
                      errorWidget: (_, _, _) => streets,
                    ),
                  // The image is centred on the place, so the pin's tip sits on the centre.
                  Center(
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(color: AppColors.action, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3), boxShadow: const [BoxShadow(color: Color(0x40101828), blurRadius: 12, offset: Offset(0, 5))]),
                      child: Center(child: dsGlyph(icon, color: Colors.white, size: 18)),
                    ),
                  ),
                  Positioned(
                    right: 10,
                    top: 10,
                    child: ExcludeSemantics(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(30), boxShadow: AppShadows.soft),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.directions_outlined, size: 15, color: AppColors.primary),
                          const SizedBox(width: 5),
                          Text('Directions', style: TextStyle(color: AppColors.textPrimary, fontSize: 12, fontWeight: FontWeight.w700)),
                        ]),
                      ),
                    ),
                  ),
                ]);
              }),
            ),
          ),
        ),
      ),
    );
  }
}

/// Google static map centred on the place; null when it cannot be drawn.
String? staticMapUrl({required String apiKey, Object? lat, Object? lng, String query = '', required double width, required double height, bool dark = false}) {
  final a = double.tryParse('${lat ?? ''}'.trim()), b = double.tryParse('${lng ?? ''}'.trim());
  final located = a != null && b != null && (a != 0 || b != 0);
  final center = located ? '$a,$b' : query.trim();
  if (apiKey.isEmpty || center.isEmpty || !width.isFinite || width <= 0) return null;
  // Google serves at most 640 wide; keep the box's shape.
  final w = width.clamp(1, 640).round();
  final h = (height * w / width).round();
  const quiet = ['feature:poi|element:labels|visibility:off', 'feature:transit|element:labels.icon|visibility:off'];
  const night = [
    'element:geometry|color:0x111a2d',
    'element:labels.text.fill|color:0x8d9ab8',
    'element:labels.text.stroke|color:0x111a2d',
    'feature:road|element:geometry|color:0x2c3b5c',
    'feature:water|element:geometry|color:0x173a5c',
  ];
  return Uri.https('maps.googleapis.com', '/maps/api/staticmap', {
    'center': center,
    'zoom': located ? '15' : '14',
    'size': '${w}x$h',
    'scale': '2',
    'language': 'en',
    'style': [if (dark) ...night, ...quiet],
    'key': apiKey,
  }).toString();
}

final class _Streets extends CustomPainter {
  const _Streets(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final road = Paint()
      ..color = color
      ..strokeWidth = 6;
    final reach = math.max(size.width, size.height) * 2;
    for (final (angle, gap) in const [(0.46, 40.0), (-1.1, 56.0)]) {
      canvas.save();
      canvas.translate(size.width / 2, size.height / 2);
      canvas.rotate(angle);
      for (var y = -reach / 2 + 11; y < reach / 2; y += gap) {
        canvas.drawLine(Offset(-reach / 2, y), Offset(reach / 2, y), road);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Streets old) => old.color != color;
}

/// Three-column grid of time buttons.
final class TimeGrid extends StatelessWidget {
  const TimeGrid({super.key, required this.slots, required this.selected, required this.onSelected});

  final List<String> slots;
  final String? selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final single = slots.any((s) => _start(s).length > 10);
        final columns = single ? 1 : 3;
        final width = (box.maxWidth - 8 * (columns - 1)) / columns;
        return Wrap(spacing: 8, runSpacing: 8, children: [
          for (final s in slots)
            Semantics(
              button: true,
              selected: s == selected,
              label: s,
              excludeSemantics: true,
              onTap: () => onSelected(s),
              child: Material(
                color: s == selected ? AppColors.action : AppColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => onSelected(s),
                  child: SizedBox(
                    width: width,
                    height: 45,
                    child: Center(child: Text(_start(s), style: TextStyle(color: s == selected ? Colors.white : AppColors.textPrimary, fontSize: 13.5, fontWeight: FontWeight.w700))),
                  ),
                ),
              ),
            ),
        ]);
      });

  /// "9:00 AM – 9:10 AM" is shown as "9:00".
  static String _start(String slot) {
    final m = RegExp(r'^\s*(\d{1,2}:\d{2})\s*([AaPp][Mm])?').firstMatch(slot);
    return m == null ? slot : m[1]!;
  }
}

/// Slots split by time of day, a few of each until "More times" is tapped.
final class DaySlots extends StatefulWidget {
  const DaySlots({super.key, required this.slots, required this.selected, required this.onSelected});

  final List<String> slots;
  final String? selected;
  final ValueChanged<String> onSelected;

  @override
  State<DaySlots> createState() => _DaySlotsState();
}

final class _DaySlotsState extends State<DaySlots> {
  final _open = <String>{};

  static String _part(String slot) {
    final m = RegExp(r'^\s*(\d{1,2}):\d{2}\s*([AaPp])').firstMatch(slot);
    if (m == null) return 'Times';
    var h = int.parse(m[1]!) % 12;
    if (m[2]!.toLowerCase() == 'p') h += 12;
    return h < 12 ? 'Morning' : (h < 17 ? 'Afternoon' : 'Evening');
  }

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<String>>{};
    for (final s in widget.slots) {
      groups.putIfAbsent(_part(s), () => []).add(s);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (i, e) in groups.entries.indexed) ...[
        Padding(
          padding: EdgeInsets.fromLTRB(2, i == 0 ? 0 : 14, 2, 8),
          child: Row(children: [
            Expanded(child: Text(e.key, style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, fontWeight: FontWeight.w600))),
            if (e.value.length > 6)
              InkWell(
                onTap: () => setState(() => _open.contains(e.key) ? _open.remove(e.key) : _open.add(e.key)),
                child: Text(_open.contains(e.key) ? 'Fewer times' : 'All ${e.value.length} times', style: TextStyle(color: AppColors.primary, fontSize: 12.5, fontWeight: FontWeight.w700)),
              ),
          ]),
        ),
        TimeGrid(
          slots: _open.contains(e.key)
              ? e.value
              : {...e.value.take(6), if (widget.selected != null && e.value.contains(widget.selected)) widget.selected!}.toList(),
          selected: widget.selected,
          onSelected: widget.onSelected,
        ),
      ],
    ]);
  }
}

/// Heading inside a scrolling screen, with an optional blue action.
final class PartTitle extends StatelessWidget {
  const PartTitle(this.title, {super.key, this.subtitle, this.action, this.onAction, this.onTap, this.top = 20, this.size = 16});

  final String title;
  final String? subtitle;
  final String? action;
  final VoidCallback? onAction;
  final VoidCallback? onTap;
  final double top;
  final double size;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: top, bottom: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: InkWell(
              onTap: onTap,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Semantics(header: true, child: Text(title, style: TextStyle(color: AppColors.textPrimary, fontSize: size, fontWeight: FontWeight.w700, letterSpacing: -0.25))),
                if (subtitle != null) Text(subtitle!, style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
              ]),
            ),
          ),
          if (action != null)
            InkWell(
              onTap: onAction,
              child: Padding(
                padding: const EdgeInsets.only(left: 12, top: 4),
                child: Text(action!, style: TextStyle(color: AppColors.primary, fontSize: 13, fontWeight: FontWeight.w700)),
              ),
            ),
        ]),
      );
}
