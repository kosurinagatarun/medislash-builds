import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/shared/widgets/network_media_image.dart';

const _sheetRise = 28.0;

/// A profile page: the photo stays where it is and the details slide up over it.
/// Back and the other round buttons stay on top, and the name appears in a bar
/// once the photo is covered.
final class OverlapProfile extends StatefulWidget {
  const OverlapProfile({
    super.key,
    required this.title,
    required this.header,
    required this.headerHeight,
    required this.onBack,
    required this.slivers,
    this.actions = const [],
    this.onRefresh,
  });

  final String title;

  /// Drawn behind the sheet, [headerHeight] tall including the status bar.
  final Widget header;
  final double headerHeight;
  final VoidCallback onBack;

  /// Round buttons on the right, usually [OverlapButton].
  final List<Widget> actions;

  /// The sheet's content.
  final List<Widget> slivers;
  final Future<void> Function()? onRefresh;

  @override
  State<OverlapProfile> createState() => _OverlapProfileState();
}

final class _OverlapProfileState extends State<OverlapProfile> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  double get _offset => _scroll.hasClients ? _scroll.offset : 0;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final header = widget.headerHeight;
    final bar = top + 60;
    // Where the sheet's top edge meets the bar.
    final meets = header - _sheetRise - bar;
    Widget view = CustomScrollView(
      controller: _scroll,
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverToBoxAdapter(child: SizedBox(height: header - _sheetRise)),
        DecoratedSliver(
          key: const ValueKey('profile-sheet'),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(_sheetRise)),
            boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 18, offset: Offset(0, -6))],
          ),
          sliver: SliverPadding(padding: const EdgeInsets.only(top: 22), sliver: SliverMainAxisGroup(slivers: widget.slivers)),
        ),
        // A short page still covers the screen below the sheet.
        SliverFillRemaining(hasScrollBody: false, child: ColoredBox(color: AppColors.background)),
      ],
    );
    if (widget.onRefresh != null) view = RefreshIndicator(color: AppColors.primary, edgeOffset: bar, onRefresh: widget.onRefresh!, child: view);

    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: header,
          child: AnimatedBuilder(
            animation: _scroll,
            // Pulling down stretches the photo; scrolling up leaves it in place under the sheet.
            builder: (context, child) => Transform.scale(scale: _offset < 0 ? 1 - _offset / header : 1, alignment: Alignment.topCenter, child: child),
            child: widget.header,
          ),
        ),
        Positioned.fill(child: view),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: bar,
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _scroll,
              builder: (context, child) => Opacity(opacity: ((_offset - meets) / 24).clamp(0.0, 1.0), child: child),
              child: AnnotatedRegion<SystemUiOverlayStyle>(
                value: AppColors.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
                child: Container(
                  color: AppColors.background,
                  padding: EdgeInsets.fromLTRB(widget.actions.length > 1 ? 116 : 72, top, widget.actions.length > 1 ? 116 : 72, 0),
                  alignment: Alignment.center,
                  child: ExcludeSemantics(child: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textPrimary, fontSize: 16, fontWeight: FontWeight.w700))),
                ),
              ),
            ),
          ),
        ),
        Positioned(left: AppSpacing.screen, top: top + 8, child: OverlapButton(tooltip: 'Back', icon: Icons.chevron_left_rounded, size: 28, onPressed: widget.onBack)),
        Positioned(right: AppSpacing.screen, top: top + 8, child: Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: widget.actions)),
      ],
    );
  }
}

/// Boxes inside the sheet, with their own surface so presses show.
Widget overlapBox(Widget child) => SliverToBoxAdapter(child: Material(type: MaterialType.transparency, child: child));

final class OverlapButton extends StatelessWidget {
  const OverlapButton({super.key, required this.tooltip, required this.icon, required this.onPressed, this.size = 20, this.badge});

  final String tooltip;
  final IconData icon;
  final double size;
  final VoidCallback onPressed;
  final String? badge;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(backgroundColor: AppColors.surface, foregroundColor: AppColors.textPrimary, minimumSize: const Size(44, 44), shape: const CircleBorder()),
        icon: Badge(isLabelVisible: badge != null, label: badge == null ? null : Text(badge!), child: Icon(icon, size: size)),
      );
}

/// Header height of [PhotoHero]; grows with larger text.
double photoHeroHeight(BuildContext context) => 288 + (MediaQuery.textScalerOf(context).scale(1) - 1) * 80;

/// Hospital and lab header: a full-width photo with the name on it.
final class PhotoHero extends StatelessWidget {
  const PhotoHero({super.key, required this.imageUrl, required this.title, this.place = '', this.pill, this.pillIcon = Icons.verified_user_outlined, this.placeholderIcon = Icons.apartment_rounded});

  final String imageUrl;
  final String title;
  final String place;
  final String? pill;
  final IconData pillIcon;
  final IconData placeholderIcon;

  static const _ink = Color(0xFF1C2740);

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Stack(fit: StackFit.expand, children: [
          ColoredBox(color: _ink, child: NetworkMediaImage(url: imageUrl, fit: BoxFit.cover, placeholderIcon: placeholderIcon, backgroundColor: _ink, memCacheWidth: 1080)),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x99101828), Color(0x22101828), Color(0xCC101828), Color(0xF0101828)],
                stops: [0, 0.35, 0.72, 1],
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: _sheetRise + 14,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (pill != null) ...[PhotoPill(text: pill!, icon: pillIcon), const SizedBox(height: 9)],
              Semantics(header: true, child: Text(title, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 25, height: 1.12, fontWeight: FontWeight.w700, letterSpacing: -0.6))),
              if (place.isNotEmpty) Text(place, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12.5, height: 1.44)),
            ]),
          ),
        ]),
      );
}

/// White pill laid on a photo.
final class PhotoPill extends StatelessWidget {
  const PhotoPill({super.key, required this.text, this.figure, this.icon, this.dark = false, this.compact = false});

  final String text;
  final String? figure;
  final IconData? icon;

  /// Dark text instead of green.
  final bool dark;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF157352);
    final color = dark ? const Color(0xFF1C2740) : (figure == null ? green : const Color(0xFF1C2740));
    return Container(
      padding: EdgeInsets.symmetric(horizontal: figure == null ? 10 : 13, vertical: figure == null ? 5 : 6),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.96), borderRadius: BorderRadius.circular(compact ? 9 : 999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 13, color: green), const SizedBox(width: 5)],
        Text.rich(TextSpan(children: [
          if (figure != null) TextSpan(text: '$figure ', style: const TextStyle(color: green, fontSize: 16, fontWeight: FontWeight.w800)),
          TextSpan(text: text, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
        ])),
      ]),
    );
  }
}
