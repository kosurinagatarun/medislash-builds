import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_icons.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/shared/widgets/ui_primitives.dart';

/// Colourful home header — brand gradient band (product-approved for Home).
final class HomeTopBar extends StatelessWidget {
  const HomeTopBar({
    super.key,
    required this.greeting,
    required this.cityName,
    required this.onCityTap,
    required this.onSearchTap,
    this.onNotificationsTap,
    this.hasUnreadNotifications = false,
  });

  final String greeting;
  final String cityName;
  final VoidCallback onCityTap;
  final VoidCallback? onNotificationsTap;
  final bool hasUnreadNotifications;
  final VoidCallback onSearchTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1578B0),
            Color(0xFF1FA2E1),
            Color(0xFF3FBF62),
            Color(0xFF6BDA80),
          ],
          stops: [0.0, 0.38, 0.78, 1.0],
        ),
      ),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          // Abstract wave lines (transparent SVG — lines only).
          Positioned.fill(
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.55,
                child: SvgPicture.asset(
                  'assets/home/lines-abstract.svg',
                  fit: BoxFit.cover,
                  alignment: Alignment.centerRight,
                  allowDrawingOutsideViewBox: true,
                ),
              ),
            ),
          ),
          // Dark left scrim — keeps logo row + greeting readable over waves.
          const Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    stops: [0.0, 0.42, 0.75, 1.0],
                    colors: [
                      Color(0xA60F172A),
                      Color(0x590F172A),
                      Color(0x1A0F172A),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 72,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      Color(0x330F172A),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              // Tight bottom — mobile was showing a large white band before service cards.
              padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.xs, AppSpacing.screen, AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          greeting,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: Colors.white.withValues(alpha: 0.92),
                                fontWeight: FontWeight.w500,
                                shadows: const [
                                  Shadow(color: Color(0x880F172A), blurRadius: 8, offset: Offset(0, 1)),
                                ],
                              ),
                        ),
                      ),
                      if (onNotificationsTap != null)
                        Semantics(
                          button: true,
                          label: hasUnreadNotifications ? 'Notifications, unread' : 'Notifications',
                          child: IconButton(
                            onPressed: onNotificationsTap,
                            tooltip: 'Notifications',
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                            icon: Badge(
                              isLabelVisible: hasUnreadNotifications,
                              smallSize: 8,
                              backgroundColor: AppColors.error,
                              child: const Icon(AppIcons.notifications, color: Colors.white),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  // Location sits on the headline row.
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          'How can we help today?',
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                height: 1.2,
                                shadows: const [
                                  Shadow(color: Color(0x990F172A), blurRadius: 10, offset: Offset(0, 1)),
                                ],
                              ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Semantics(
                        button: true,
                        label: 'Select city, currently $cityName',
                        child: InkWell(
                          onTap: onCityTap,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: AppColors.surface.withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(AppIcons.location, color: Colors.white, size: 16),
                                const SizedBox(width: 4),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 96),
                                  child: Text(
                                    cityName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                      shadows: [
                                        Shadow(color: Color(0x660F172A), blurRadius: 4, offset: Offset(0, 1)),
                                      ],
                                    ),
                                  ),
                                ),
                                const Icon(Icons.expand_more_rounded, color: Colors.white, size: 18),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Material(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    elevation: 0,
                    shadowColor: const Color(0x330F172A),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      onTap: onSearchTap,
                      child: Container(
                        height: 48,
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF0F172A).withValues(alpha: 0.1),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Icon(AppIcons.search, color: AppColors.textMuted, size: 22),
                            SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                'Search treatments, hospitals, doctors…',
                                style: TextStyle(
                                  color: AppColors.disabled,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Quick actions — full card images only (text baked into artwork).
final class QuickServicesGrid extends StatelessWidget {
  const QuickServicesGrid({super.key});

  @override
  Widget build(BuildContext context) {
    final items = const <_ServiceItem>[
      _ServiceItem(
        label: 'Book doctor',
        route: RoutePaths.doctors,
        imageAsset: 'assets/home/service-doctor.webp',
      ),
      _ServiceItem(
        label: 'Lab tests',
        route: RoutePaths.diagnostics,
        imageAsset: 'assets/home/service-lab.webp',
      ),
      _ServiceItem(
        label: 'Hospitals',
        route: RoutePaths.hospitals,
        imageAsset: 'assets/home/service-hospital.webp',
      ),
      _ServiceItem(
        label: 'Home care',
        route: RoutePaths.homeCare,
        imageAsset: 'assets/home/service-home.webp',
      ),
    ];

    // Artwork is 338×236 (@2x) → aspect 338/236 for pixel-perfect fill.
    const artAspect = 338 / 236;

    return Padding(
      // Minimal top gap under header (native phones exaggerated AppSpacing.md).
      padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.xs, AppSpacing.screen, 0),
      child: GridView.builder(
        itemCount: items.length,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: AppSpacing.sm,
          crossAxisSpacing: AppSpacing.sm,
          childAspectRatio: artAspect,
        ),
        itemBuilder: (context, i) => FadeSlideIn(
          delay: Duration(milliseconds: 40 * i),
          offsetY: 8,
          child: _ServiceTile(item: items[i]),
        ),
      ),
    );
  }
}

final class _ServiceItem {
  const _ServiceItem({
    required this.label,
    required this.route,
    required this.imageAsset,
  });

  final String label;
  final String route;
  final String imageAsset;
}

final class _ServiceTile extends StatelessWidget {
  const _ServiceTile({required this.item});

  final _ServiceItem item;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: item.label,
      child: Material(
        color: Colors.transparent,
        elevation: 0,
        child: InkWell(
          onTap: () {
            if (item.route == RoutePaths.homeCare) {
              context.push(item.route);
            } else {
              context.go(item.route);
            }
          },
          // Fill the grid cell — contain letterboxed on tall phone cells / DPR rounding.
          child: SizedBox.expand(
            child: Image.asset(
              item.imageAsset,
              fit: BoxFit.cover,
              alignment: Alignment.center,
              filterQuality: FilterQuality.medium,
              cacheWidth: (200 * MediaQuery.devicePixelRatioOf(context)).round(),
              errorBuilder: (_, __, ___) => Center(
                child: Text(
                  item.label,
                  style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Hero promo — healthcare photo + brand overlay + clear CTA.
final class HomeHealthcareHero extends StatelessWidget {
  const HomeHealthcareHero({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.md, AppSpacing.screen, 0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        child: SizedBox(
          height: 168,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                'assets/home/doctor-bg.webp',
                fit: BoxFit.cover,
                alignment: Alignment.centerRight,
                filterQuality: FilterQuality.medium,
                cacheWidth: (MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context))
                    .round()
                    .clamp(320, 1200),
                errorBuilder: (_, __, ___) => ColoredBox(color: AppColors.primary),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Color(0xF21FA2E1),
                      Color(0x991FA2E1),
                      Color(0x336BDA80),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'World-class healthcare,\nmade simple',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Find trusted hospitals, specialists and treatments.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.92),
                        fontSize: 12.5,
                        height: 1.35,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: () => context.go(RoutePaths.doctors),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.surface,
                        foregroundColor: AppColors.primary,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        minimumSize: const Size(0, 40),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
                        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                      child: const Text('Explore doctors'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Medical journey / tourism assist panel — secondary green surface.
final class HomeJourneyPanel extends StatelessWidget {
  const HomeJourneyPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.md, AppSpacing.screen, 0),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(RoutePaths.secondOpinion),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.tone(0xFFEDFBF0), AppColors.tone(0xFFD8F6E0), AppColors.tone(0xFFEAF6FD)],
              ),
              border: Border.all(color: AppColors.secondary.withValues(alpha: 0.35)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.secondary.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Icon(AppIcons.travel, color: AppColors.success, size: 24),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Your medical journey, simplified',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'Treatment, travel and stay — support at every step.',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.35,
                            color: AppColors.textMuted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(AppIcons.chevronRight, color: AppColors.success),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
