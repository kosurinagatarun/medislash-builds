import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/book/data/hospital_display_title.dart';
import 'package:medislashapk/features/labs/data/lab_catalog_logic.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/entity_widgets.dart';
import 'package:medislashapk/shared/widgets/network_media_image.dart';
import 'package:medislashapk/shared/widgets/ui_primitives.dart';

final class OffersCarousel extends StatefulWidget {
  const OffersCarousel({super.key, required this.banners});

  final List<Map<String, dynamic>> banners;

  @override
  State<OffersCarousel> createState() => _OffersCarouselState();
}

final class _OffersCarouselState extends State<OffersCarousel> {
  final _page = PageController(viewportFraction: 0.88);
  int _index = 0;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.banners.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        AppSectionTitle(
          title: 'Offers & updates',
          accentColor: AppColors.primaryBlue,
        ),
        SizedBox(
          height: 132,
          child: PageView.builder(
            controller: _page,
            onPageChanged: (i) => setState(() => _index = i),
            itemCount: widget.banners.length.clamp(0, 8),
            itemBuilder: (context, index) {
              final banner = widget.banners[index];
              final url = entityImageUrl(banner);
              return AnimatedScale(
                scale: _index == index ? 1 : 0.94,
                duration: AppMotion.fast,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    child: url.isEmpty
                        ? Container(
                            color: AppColors.primary.withValues(alpha: 0.1),
                          )
                        : NetworkMediaImage(
                            url: url,
                            fit: BoxFit.cover,
                            backgroundColor: AppColors.surfaceContainerHighest,
                          ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            widget.banners.length.clamp(0, 8),
            (i) => AnimatedContainer(
              duration: AppMotion.fast,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: _index == i ? 18 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: _index == i
                    ? AppColors.primary
                    : AppColors.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

final class DepartmentsScroller extends StatelessWidget {
  const DepartmentsScroller({super.key, required this.departments});

  final List<Map<String, dynamic>> departments;

  static List<Color> get _colors => [
    AppColors.primaryBlue,
    AppColors.accentGreen,
    Color(0xFF8B5CF6),
    AppColors.warning,
    Color(0xFFEC4899),
    Color(0xFF06B6D4),
  ];

  @override
  Widget build(BuildContext context) {
    if (departments.isEmpty) return const SizedBox.shrink();
    final shown = departments.take(12).toList();
    return Column(
      children: [
        AppSectionTitle(
          title: 'Departments',
          actionLabel: 'See all',
          onAction: () => context.push(RoutePaths.departments),
        ),
        SizedBox(
          height: 96,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            scrollDirection: Axis.horizontal,
            itemCount: shown.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final dept = shown[index];
              final color = _colors[index % _colors.length];
              return InkWell(
                onTap: () {
                  final slug =
                      dept['seo_slug']?.toString() ??
                      dept['slug']?.toString() ??
                      '${dept['id']}';
                  context.push('/department/$slug');
                },
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: SizedBox(
                  width: 72,
                  child: Column(
                    children: [
                      ClipOval(
                        child: SizedBox(
                          width: 52,
                          height: 52,
                          child: ColoredBox(
                            color: color.withValues(alpha: 0.12),
                            child: NetworkMediaImage(
                              url: entityImageUrl(dept),
                              width: 52,
                              height: 52,
                              fit: BoxFit.cover,
                              backgroundColor: color.withValues(alpha: 0.12),
                              placeholderIcon: Icons.medical_services_outlined,
                              memCacheWidth:
                                  (52 * MediaQuery.devicePixelRatioOf(context))
                                      .round(),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        entityTitle(dept),
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          height: 1.15,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Auto-scrolling trusted partner logos (website homepage marquee).
final class PartnersMarqueeStrip extends StatefulWidget {
  const PartnersMarqueeStrip({super.key, required this.partners, this.onTap});

  final List<Map<String, dynamic>> partners;
  final void Function(Map<String, dynamic> partner)? onTap;

  @override
  State<PartnersMarqueeStrip> createState() => _PartnersMarqueeStripState();
}

final class _PartnersMarqueeStripState extends State<PartnersMarqueeStrip> {
  final _scroll = ScrollController();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void didUpdateWidget(covariant PartnersMarqueeStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.partners.length != widget.partners.length) {
      _timer?.cancel();
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  void _start() {
    if (!mounted || widget.partners.isEmpty) return;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 40), (_) {
      if (!_scroll.hasClients) return;
      final max = _scroll.position.maxScrollExtent;
      if (max <= 0) return;
      final next = _scroll.offset + 0.6;
      if (next >= max) {
        _scroll.jumpTo(0);
      } else {
        _scroll.jumpTo(next);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.partners.isEmpty) return const SizedBox.shrink();
    // Duplicate for a seamless loop.
    final loop = [...widget.partners, ...widget.partners];
    final dpr = MediaQuery.devicePixelRatioOf(context);

    return Column(
      children: [
        AppSectionTitle(
          title: 'Our partners',
          subtitle: 'Trusted hospitals & care brands',
          accentColor: AppColors.primary,
        ),
        SizedBox(
          height: 72,
          child: ListView.separated(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
            itemCount: loop.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final partner = loop[index];
              final logo = entityImageUrl(partner);
              final name = partner['name']?.toString() ?? 'Partner';
              return Semantics(
                button: widget.onTap != null,
                label: name,
                child: Material(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: InkWell(
                    onTap: widget.onTap == null
                        ? null
                        : () => widget.onTap!(partner),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    child: Ink(
                      width: 128,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: logo.isEmpty
                          ? Center(
                              child: Text(
                                name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            )
                          : NetworkMediaImage(
                              url: logo,
                              fit: BoxFit.contain,
                              memCacheWidth: (128 * dpr).round(),
                              backgroundColor: AppColors.surfaceSubtle,
                              placeholderIcon: Icons.business_outlined,
                            ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
      ],
    );
  }
}

final class HospitalsFeatured extends StatelessWidget {
  const HospitalsFeatured({
    super.key,
    required this.title,
    required this.items,
    required this.onSeeAll,
    required this.onTapItem,
  });

  final String title;
  final List<Map<String, dynamic>> items;
  final VoidCallback onSeeAll;
  final void Function(Map<String, dynamic>) onTapItem;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    const cardWidth = 236.0;
    const cardHeight = 222.0;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Column(
      children: [
        AppSectionTitle(
          title: title,
          subtitle: 'Compare hospitals in your city',
          actionLabel: 'View all',
          onAction: onSeeAll,
          accentColor: AppColors.primary,
        ),
        SizedBox(
          height: cardHeight,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
            scrollDirection: Axis.horizontal,
            itemCount: items.length.clamp(0, 10),
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final item = items[index];
              final image = entityImageUrl(item);
              final hasSavings = hospitalSavingsTiers(item).isNotEmpty;
              return SizedBox(
                width: cardWidth,
                height: cardHeight,
                child: Material(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onTapItem(item),
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    child: Ink(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            height: 112,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                image.isEmpty
                                    ? ColoredBox(
                                        color: AppColors.primaryTint,
                                        child: Icon(
                                          Icons.apartment_rounded,
                                          size: 36,
                                          color: AppColors.primary.withValues(
                                            alpha: 0.7,
                                          ),
                                        ),
                                      )
                                    : NetworkMediaImage(
                                        url: image,
                                        fit: BoxFit.cover,
                                        placeholderIcon:
                                            Icons.apartment_rounded,
                                        backgroundColor: AppColors.primaryTint,
                                        memCacheWidth: (cardWidth * dpr)
                                            .round(),
                                      ),
                                const DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.transparent,
                                        Color(0x140F172A),
                                      ],
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: 10,
                                  right: 10,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.surface,
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.sm,
                                      ),
                                      border: Border.all(
                                        color: AppColors.border,
                                      ),
                                    ),
                                    child: Text(
                                      'Hospital',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                12,
                                10,
                                12,
                                10,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    hospitalBranchDisplayTitle(item),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                      height: 1.2,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  if (hasSavings) ...[
                                    const SizedBox(height: 8),
                                    HospitalSavingsPanel(
                                      item: item,
                                      compact: true,
                                    ),
                                  ] else if (hospitalAreaLine(item) !=
                                      null) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      hospitalAreaLine(item)!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: AppColors.textMuted,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

final class DoctorsSpotlight extends StatelessWidget {
  const DoctorsSpotlight({
    super.key,
    required this.doctors,
    required this.onSeeAll,
    required this.onDoctorTap,
    required this.onBookTap,
  });

  final List<Map<String, dynamic>> doctors;
  final VoidCallback onSeeAll;
  final void Function(Map<String, dynamic>) onDoctorTap;
  final void Function(Map<String, dynamic>) onBookTap;

  @override
  Widget build(BuildContext context) {
    if (doctors.isEmpty) return const SizedBox.shrink();
    const cardWidth = 168.0;
    const cardHeight = 276.0;

    return Column(
      children: [
        AppSectionTitle(
          title: 'Top doctors',
          subtitle: 'Trusted specialists near you',
          actionLabel: 'View all',
          onAction: onSeeAll,
          accentColor: AppColors.primary,
        ),
        SizedBox(
          height: cardHeight,
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              4,
              AppSpacing.screen,
              10,
            ),
            scrollDirection: Axis.horizontal,
            itemCount: doctors.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final doctor = doctors[index];
              return SizedBox(
                width: cardWidth,
                height: cardHeight - 14,
                child: DoctorCatalogCard(
                  doctor: doctor,
                  compact: true,
                  padded: false,
                  onTap: () => onDoctorTap(doctor),
                  onBook: () => onBookTap(doctor),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

final class LabsStrip extends StatelessWidget {
  const LabsStrip({
    super.key,
    required this.labs,
    required this.onSeeAll,
    required this.onTap,
  });

  final List<Map<String, dynamic>> labs;
  final VoidCallback onSeeAll;
  final void Function(Map<String, dynamic>) onTap;

  @override
  Widget build(BuildContext context) {
    if (labs.isEmpty) return const SizedBox.shrink();
    final shown = diversifyLabsByOrganisation(labs, limit: 4);
    final dpr = MediaQuery.devicePixelRatioOf(context);

    return Column(
      children: [
        AppSectionTitle(
          title: 'Diagnostic labs',
          subtitle: 'Trusted centres for accurate reports',
          actionLabel: 'View all',
          onAction: onSeeAll,
          accentColor: AppColors.primary,
        ),
        SizedBox(
          height: 168,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
            scrollDirection: Axis.horizontal,
            itemCount: shown.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final lab = shown[index];
              final image = entityImageUrl(lab);
              final title = diagnosticLabDisplayTitle(lab);
              final address = lab['address']?.toString().trim() ?? '';
              final area =
                  lab['locality']?.toString().trim() ??
                  lab['area']?.toString().trim() ??
                  lab['city_title']?.toString().trim() ??
                  '';

              return SizedBox(
                width: 236,
                child: Material(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onTap(lab),
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    child: Ink(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            height: 88,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                if (image.isEmpty)
                                  ColoredBox(
                                    color: AppColors.primaryTint,
                                    child: Center(
                                      child: Icon(
                                        Icons.science_outlined,
                                        color: AppColors.primary.withValues(
                                          alpha: 0.7,
                                        ),
                                        size: 32,
                                      ),
                                    ),
                                  )
                                else
                                  NetworkMediaImage(
                                    url: image,
                                    fit: BoxFit.cover,
                                    placeholderIcon: Icons.science_outlined,
                                    backgroundColor: AppColors.primaryTint,
                                    memCacheWidth: (236 * dpr).round(),
                                  ),
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  bottom: 0,
                                  child: Container(
                                    height: 3,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                12,
                                10,
                                12,
                                10,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                      color: AppColors.textPrimary,
                                      height: 1.2,
                                    ),
                                  ),
                                  if (address.isNotEmpty ||
                                      area.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      area.isNotEmpty ? area : address,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: AppColors.textMuted,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}


final class TestimonialsCarousel extends StatelessWidget {
  const TestimonialsCarousel({super.key, required this.items});

  final List<Map<String, dynamic>> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        AppSectionTitle(
          title: 'What patients say',
          accentColor: AppColors.accentMint,
        ),
        SizedBox(
          height: 148,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            scrollDirection: Axis.horizontal,
            itemCount: items.length.clamp(0, 8),
            separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
            itemBuilder: (context, index) {
              final item = items[index];
              final rating = item['rating'] ?? item['stars'] ?? 5;
              return SizedBox(
                width: 280,
                height: 148,
                child: AppCard(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '★ $rating',
                        style: TextStyle(
                          color: AppColors.accentGreen,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        item['review']?.toString() ??
                            item['comment']?.toString() ??
                            item['description']?.toString() ??
                            '',
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.textMuted,
                          height: 1.4,
                        ),
                      ),
                      Text(
                        item['name']?.toString() ??
                            item['patient_name']?.toString() ??
                            'Patient',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

final class HowItWorksTimeline extends StatelessWidget {
  const HowItWorksTimeline({super.key, required this.steps});

  final List<String> steps;

  @override
  Widget build(BuildContext context) {
    final valid = steps.where((s) => s.trim().isNotEmpty).toList();
    if (valid.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'How it works',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: AppSpacing.md),
            for (var i = 0; i < valid.length; i++)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    children: [
                      CircleAvatar(
                        radius: 14,
                        backgroundColor: AppColors.accentGreen,
                        child: Text(
                          '${i + 1}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (i < valid.length - 1)
                        Container(
                          width: 2,
                          height: 28,
                          color: AppColors.accentGreen.withValues(alpha: 0.3),
                        ),
                    ],
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: Text(
                        valid[i],
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

final class UpcomingVisitBanner extends StatelessWidget {
  const UpcomingVisitBanner({
    super.key,
    required this.doctorName,
    required this.dateTime,
    required this.onTap,
  });

  final String doctorName;
  final String dateTime;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, 8, AppSpacing.md, 0),
      child: AppCard(
        onTap: onTap,
        accentColor: AppColors.accentGreen,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.accentGreen.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Column(
                children: [
                  Icon(Icons.event, color: AppColors.accentGreen, size: 20),
                  Text(
                    'Next',
                    style: TextStyle(
                      color: AppColors.accentGreen,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    doctorName,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    dateTime,
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}
