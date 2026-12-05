import "package:flutter/material.dart";

import "package:medislashapk/core/theme/app_theme.dart";
import "package:medislashapk/features/book/data/doctor_branch_logic.dart";
import "package:medislashapk/features/book/data/doctor_rating_display.dart";
import "package:medislashapk/features/book/data/hospital_display_title.dart";
import "package:medislashapk/shared/widgets/app_widgets.dart";
import "package:medislashapk/shared/widgets/network_media_image.dart";
import "package:medislashapk/shared/widgets/ui_primitives.dart";
import "package:medislashapk/features/book/data/hospital_fee.dart";

final class EntityListTile extends StatelessWidget {
  const EntityListTile({
    super.key,
    required this.title,
    this.subtitle,
    this.imageUrl,
    this.trailing,
    this.onTap,
    this.imageFit = BoxFit.cover,
    this.imagePadding = EdgeInsets.zero,
    this.distanceLabel,
  });

  final String title;
  final String? subtitle;

  /// Nearby-search fallback only: `1.6 km from Safilguda`.
  final String? distanceLabel;
  final String? imageUrl;
  final Widget? trailing;
  final VoidCallback? onTap;
  final BoxFit imageFit;
  final EdgeInsetsGeometry imagePadding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xxs + 1,
      ),
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadius.md),
        elevation: 0,
        shadowColor: AppColors.primary.withValues(alpha: 0.08),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: onTap,
          splashColor: AppColors.primaryBlue.withValues(alpha: 0.08),
          child: Container(
            constraints: const BoxConstraints(minHeight: 72),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.divider, width: 0.8),
              boxShadow: AppShadows.soft,
            ),
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  child: ColoredBox(
                    color: AppColors.primaryBlue.withValues(alpha: 0.08),
                    child: Padding(
                      padding: imagePadding,
                      child: _Avatar(imageUrl: imageUrl, fit: imageFit),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                      if (distanceLabel != null) ...[
                        const SizedBox(height: 4),
                        NearbyDistanceLine(distanceLabel!),
                      ],
                    ],
                  ),
                ),
                if (trailing != null) trailing!,
                if (onTap != null && trailing == null)
                  Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textMuted,
                    size: 22,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final class _Avatar extends StatelessWidget {
  const _Avatar({this.imageUrl, this.size = 56, this.fit = BoxFit.cover});
  final String? imageUrl;
  final double size;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return NetworkMediaImage(
      url: imageUrl,
      width: size,
      height: size,
      fit: fit,
      memCacheWidth: (size * dpr).round(),
      backgroundColor: AppColors.primaryBlue.withValues(alpha: 0.08),
    );
  }
}

/// Small `1.6 km from {place}` line for cards in a nearby-search fallback list.
final class NearbyDistanceLine extends StatelessWidget {
  const NearbyDistanceLine(this.label, {super.key, this.fontSize = 12});

  final String label;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(Icons.near_me_outlined, size: fontSize + 1, color: AppColors.primaryBlue),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColors.primaryBlue,
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

/// Calm notice above a nearby-search fallback list.
final class NearbyFallbackNotice extends StatelessWidget {
  const NearbyFallbackNotice(
    this.message, {
    super.key,
    this.padding = const EdgeInsets.fromLTRB(
      AppSpacing.md,
      0,
      AppSpacing.md,
      AppSpacing.sm,
    ),
  });

  final String message;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.primaryTint,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.divider, width: 0.8),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.only(top: 1),
              child: Icon(
                Icons.info_outline_rounded,
                size: 16,
                color: AppColors.primaryBlue,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 12.5,
                  height: 1.35,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class DoctorCatalogCard extends StatelessWidget {
  const DoctorCatalogCard({
    super.key,
    required this.doctor,
    this.onTap,
    this.onBook,
    this.padded = true,
    this.compact = false,
    this.distanceLabel,
  });

  final Map<String, dynamic> doctor;

  /// Nearby-search fallback only: `1.6 km from Safilguda`.
  final String? distanceLabel;
  final VoidCallback? onTap;
  final VoidCallback? onBook;
  final bool padded;

  /// Grid layout: vertical card filling cell height with photo + key details.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (compact) return _buildCompact(context);

    final title = _doctorName(doctor);
    final clinic = hospitalBranchDisplayTitle(doctor);
    final multiHospital = doctorHasMultipleHospitals(doctor);
    final branchCount = doctorBranches(doctor).length;
    final deptSpec = [
      doctor['department_name']?.toString(),
      doctor['specialization']?.toString(),
    ].where((e) => e != null && e.trim().isNotEmpty).join(' · ');
    final display = doctorDisplayRating(doctor);
    final exp = doctor['ex_year']?.toString();
    final fee = double.tryParse(doctor['opd_fee']?.toString() ?? '') ?? 0;
    final discount =
        double.tryParse(doctor['opd_discount_percent']?.toString() ?? '') ?? 0;
    final discounted = discount > 0 ? fee - (fee * discount / 100) : fee;
    final appointments =
        int.tryParse(doctor['total_appointment_done']?.toString() ?? '') ?? 0;
    final stop = doctor['stop_booking'] == 1 || doctor['stop_booking'] == '1';
    final imageUrl = entityImageUrl(doctor);

    return Padding(
      padding: padded
          ? const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.sm,
            )
          : EdgeInsets.zero,
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.divider),
              boxShadow: AppShadows.card,
            ),
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      child: _Avatar(imageUrl: imageUrl, size: 88),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          if (clinic.isNotEmpty && clinic != 'Hospital') ...[
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Icon(
                                  Icons.local_hospital,
                                  size: 14,
                                  color: AppColors.textMuted,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    multiHospital
                                        ? '$branchCount hospital branches'
                                        : clinic,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: AppColors.textMuted,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          if (deptSpec.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              deptSpec,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                          if (distanceLabel != null) ...[
                            const SizedBox(height: 4),
                            NearbyDistanceLine(distanceLabel!, fontSize: 12.5),
                          ],
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              if (!display.isPlaceholder) ...List.generate(5, (i) {
                                final filled = display.rating >= i + 0.5;
                                return Icon(
                                  filled ? Icons.star : Icons.star_border,
                                  size: 14,
                                  color: AppColors.warning,
                                );
                              }),
                              const SizedBox(width: 4),
                              Text(
                                display.compactLabel,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          if (exp != null && exp.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              'Exp $exp+ Years',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                          ],
                          if (fee <= 0 && _offersOpd(doctor)) ...[
                            const SizedBox(height: 4),
                            Text(
                              kFeeAsPerHospital,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                          if (fee > 0) ...[
                            const SizedBox(height: 4),
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 6,
                              children: [
                                Text(
                                  'OPD Fee:',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                    color: AppColors.primaryBlue,
                                  ),
                                ),
                                if (discount > 0)
                                  Text(
                                    '₹${fee.toStringAsFixed(0)}',
                                    style: TextStyle(
                                      decoration: TextDecoration.lineThrough,
                                      color: AppColors.textMuted,
                                      fontSize: 13,
                                    ),
                                  ),
                                Text(
                                  '₹${discounted.toStringAsFixed(0)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              if (discount > 0)
                                _discountBadge(
                                  'OPD: ${discount.toStringAsFixed(0)}% OFF',
                                  AppColors.accentGreen,
                                ),
                              if (_pct(
                                    doctor['video_consultation_discount_percent'],
                                  ) >
                                  0)
                                _discountBadge(
                                  'Video: ${_pct(doctor['video_consultation_discount_percent']).toStringAsFixed(0)}% OFF',
                                  AppColors.primaryBlue,
                                ),
                              if (_pct(doctor['emergency_discount_percent']) >
                                  0)
                                _discountBadge(
                                  'Emergency: ${_pct(doctor['emergency_discount_percent']).toStringAsFixed(0)}% OFF',
                                  const Color(0xFFDC2626),
                                ),
                              if (_pct(doctor['home_visit_discount_percent']) >
                                  0)
                                _discountBadge(
                                  'Home Visit: ${_pct(doctor['home_visit_discount_percent']).toStringAsFixed(0)}% OFF',
                                  const Color(0xFF7C3AED),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Divider(height: 1),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.person_outline,
                      size: 14,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        appointments == 0
                            ? 'New to the platform'
                            : '$appointments Appointments Done',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (onBook != null && !stop)
                      TextButton(
                        onPressed: onBook,
                        style: TextButton.styleFrom(
                          backgroundColor: AppColors.accentGreen.withValues(
                            alpha: 0.12,
                          ),
                          foregroundColor: AppColors.accentGreen,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text(
                          'Book',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
                if (stop) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.tone(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Currently not accepting appointments',
                      style: TextStyle(
                        color: AppColors.inkTone(0xFFB91C1C),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompact(BuildContext context) {
    final title = _doctorName(doctor);
    final clinic = hospitalBranchDisplayTitle(doctor);
    final spec = doctor['specialization']?.toString().trim().isNotEmpty == true
        ? doctor['specialization'].toString().trim()
        : (doctor['department_name']?.toString().trim() ?? '');
    final display = doctorDisplayRating(doctor);
    final expRaw = doctor['ex_year']?.toString().trim() ?? '';
    final expLabel = expRaw.isEmpty ? null : '$expRaw+ yrs';
    final fee = double.tryParse(doctor['opd_fee']?.toString() ?? '') ?? 0;
    final discount =
        double.tryParse(doctor['opd_discount_percent']?.toString() ?? '') ?? 0;
    final discounted = discount > 0 ? fee - (fee * discount / 100) : fee;
    final stop = doctor['stop_booking'] == 1 || doctor['stop_booking'] == '1';
    final imageUrl = entityImageUrl(doctor);
    final dpr = MediaQuery.devicePixelRatioOf(context);

    // Calm grid card: inset portrait, same facts (rating, offer, experience, fee, Book).
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        boxShadow: AppShadows.soft,
      ),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.xl),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    child: AspectRatio(
                      aspectRatio: 5 / 4,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ColoredBox(
                            color: AppColors.primaryTint,
                            child: NetworkMediaImage(
                              url: imageUrl,
                              fit: BoxFit.cover,
                              alignment: Alignment.topCenter,
                              memCacheWidth: (220 * dpr).round(),
                              placeholderIcon: Icons.person_outline,
                              backgroundColor: AppColors.primaryTint,
                            ),
                          ),
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Color(0x00000000),
                                  Color(0x00000000),
                                  Color(0x400F172A),
                                ],
                                stops: [0.0, 0.72, 1.0],
                              ),
                            ),
                          ),
                          Positioned(
                            top: 8,
                            left: 8,
                            child: _ImagePill(
                              background: AppColors.white.withValues(
                                alpha: 0.95,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.star_rounded,
                                    size: 12,
                                    color: AppColors.warning,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    display.valueLabel,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (discount > 0)
                            Positioned(
                              top: 8,
                              right: 8,
                              child: _ImagePill(
                                background: AppColors.secondary,
                                child: Text(
                                  '${discount.toStringAsFixed(0)}% off',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          if (expLabel != null)
                            Positioned(
                              left: 8,
                              bottom: 8,
                              child: _ImagePill(
                                background: const Color(0xE60F172A),
                                child: Text(
                                  expLabel,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                    letterSpacing: 0.1,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                          height: 1.2,
                          letterSpacing: -0.2,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (spec.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          spec,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.primary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            height: 1.2,
                          ),
                        ),
                      ],
                      if (clinic.isNotEmpty && clinic != 'Hospital') ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(
                              Icons.local_hospital_outlined,
                              size: 13,
                              color: AppColors.textMuted.withValues(alpha: 0.9),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                clinic,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textMuted,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (distanceLabel != null) ...[
                        const SizedBox(height: 4),
                        NearbyDistanceLine(distanceLabel!, fontSize: 11),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: fee > 0
                                ? Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      if (discount > 0)
                                        Text(
                                          '₹${fee.toStringAsFixed(0)}',
                                          style: TextStyle(
                                            decoration:
                                                TextDecoration.lineThrough,
                                            color: AppColors.textMuted,
                                            fontSize: 11,
                                            height: 1.1,
                                          ),
                                        ),
                                      Text(
                                        '₹${discounted.toStringAsFixed(0)}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.textPrimary,
                                          height: 1.1,
                                          letterSpacing: -0.3,
                                        ),
                                      ),
                                    ],
                                  )
                                : Text(
                                    kFeeAsPerHospital,
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                          ),
                          if (stop)
                            Text(
                              'Unavailable',
                              style: TextStyle(
                                color: AppColors.error,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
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

  static String _doctorName(Map<String, dynamic> d) {
    final first = d['f_name']?.toString().trim() ?? '';
    final last = d['l_name']?.toString().trim() ?? '';
    final combined = '$first $last'.trim();
    if (combined.isNotEmpty) return combined;
    return d['name']?.toString() ?? 'Doctor';
  }

  static double _pct(dynamic v) => double.tryParse(v?.toString() ?? '') ?? 0;

  static Widget _discountBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Compact overlay chip for photo-led cards (rating / exp / offer).
final class _ImagePill extends StatelessWidget {
  const _ImagePill({required this.child, required this.background});

  final Widget child;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: child,
    );
  }
}

final class LabCatalogCard extends StatelessWidget {
  const LabCatalogCard({
    super.key,
    required this.title,
    this.subtitle,
    this.imageUrl,
    this.isNetwork = false,
    this.homeCollection = false,
    this.visitBooking = false,
    this.featured = false,
    this.discountBadges = const [],
    this.ctaLabel = 'View tests and book',
    this.onTap,
    this.padded = true,
  });

  final String title;
  final String? subtitle;
  final String? imageUrl;
  final bool isNetwork;
  final bool homeCollection;
  final bool visitBooking;
  final bool featured;
  final List<({String label, bool highlight})> discountBadges;
  final String ctaLabel;
  final VoidCallback? onTap;
  final bool padded;

  @override
  Widget build(BuildContext context) {
    if (!padded) return _buildGrid(context);

    final resolvedImage = resolveMediaUrl(imageUrl);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(
                color: featured
                    ? AppColors.primaryBlue.withValues(alpha: 0.45)
                    : AppColors.divider,
              ),
              boxShadow: AppShadows.card,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppRadius.lg),
                  ),
                  child: SizedBox(
                    height: 148,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ColoredBox(
                          color: AppColors.primaryBlue.withValues(alpha: 0.08),
                          child: resolvedImage.isEmpty
                              ? Icon(
                                  Icons.biotech,
                                  color: AppColors.primaryBlue,
                                  size: 40,
                                )
                              : NetworkMediaImage(
                                  url: resolvedImage,
                                  fit: BoxFit.cover,
                                  placeholderIcon: Icons.biotech,
                                  backgroundColor: AppColors.primaryBlue
                                      .withValues(alpha: 0.08),
                                  memCacheWidth:
                                      (MediaQuery.sizeOf(context).width *
                                              MediaQuery.devicePixelRatioOf(
                                                context,
                                              ))
                                          .round()
                                          .clamp(120, 900),
                                ),
                        ),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Colors.transparent, Color(0x880F2A44)],
                            ),
                          ),
                        ),
                        if (featured)
                          Positioned(
                            top: 8,
                            left: 8,
                            child: _listingBadge(
                              'Featured',
                              const Color(0xFF2563EB),
                              Colors.white,
                            ),
                          ),
                        Positioned(
                          top: 8,
                          right: 8,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              _listingBadge(
                                isNetwork ? 'Lab network' : 'Lab location',
                                const Color(0xFFF3E8FF),
                                const Color(0xFF6B21A8),
                              ),
                              if (visitBooking) ...[
                                const SizedBox(height: 4),
                                _listingBadge(
                                  'Visit booking',
                                  const Color(0xFFFFEDD5),
                                  const Color(0xFF9A3412),
                                ),
                              ],
                              if (homeCollection) ...[
                                const SizedBox(height: 4),
                                _listingBadge(
                                  'Home collection available',
                                  const Color(0xFFDCFCE7),
                                  const Color(0xFF166534),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (discountBadges.isNotEmpty)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                              child: Row(
                                children: [
                                  for (final b in discountBadges)
                                    Padding(
                                      padding: const EdgeInsets.only(right: 4),
                                      child: _listingBadge(
                                        b.label,
                                        b.highlight
                                            ? const Color(0xFFEA580C)
                                            : AppColors.primaryBlue,
                                        Colors.white,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.sm,
                    AppSpacing.sm,
                    AppSpacing.sm,
                    AppSpacing.sm,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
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

  Widget _buildGrid(BuildContext context) {
    final resolvedImage = resolveMediaUrl(imageUrl);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final multi = isNetwork;
    final serviceLine = [
      if (visitBooking) 'Lab visit',
      if (homeCollection) 'Home collection',
    ].join(' · ');

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        boxShadow: AppShadows.soft,
      ),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.xl),
              border: Border.all(
                color: featured
                    ? AppColors.primary.withValues(alpha: 0.45)
                    : AppColors.border,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    child: AspectRatio(
                      aspectRatio: 4 / 3,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ColoredBox(
                            color: AppColors.primaryTint,
                            child: resolvedImage.isEmpty
                                ? Icon(
                                    Icons.biotech_rounded,
                                    color: AppColors.primary.withValues(
                                      alpha: 0.65,
                                    ),
                                    size: 36,
                                  )
                                : NetworkMediaImage(
                                    url: resolvedImage,
                                    fit: BoxFit.cover,
                                    alignment: Alignment.center,
                                    memCacheWidth: (240 * dpr).round(),
                                    placeholderIcon: Icons.biotech_rounded,
                                    backgroundColor: AppColors.primaryTint,
                                  ),
                          ),
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Color(0x00000000),
                                  Color(0x00000000),
                                  Color(0x550F172A),
                                ],
                                stops: [0.0, 0.55, 1.0],
                              ),
                            ),
                          ),
                          Positioned(
                            top: 8,
                            left: 8,
                            child: _ImagePill(
                              background: AppColors.white.withValues(
                                alpha: 0.95,
                              ),
                              child: Text(
                                featured
                                    ? 'Featured'
                                    : (multi ? 'Network' : 'Lab'),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          height: 1.2,
                          letterSpacing: -0.2,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(
                              Icons.place_outlined,
                              size: 13,
                              color: AppColors.textMuted.withValues(alpha: 0.9),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                subtitle!.trim(),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppColors.textMuted,
                                  fontSize: 11,
                                  height: 1.25,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (serviceLine.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          serviceLine,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      if (discountBadges.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          children: [
                            for (final b in discountBadges.take(2))
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: b.highlight
                                      ? AppColors.tone(0xFFFFF7ED)
                                      : AppColors.primaryTint,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.sm,
                                  ),
                                  border: Border.all(
                                    color: b.highlight
                                        ? AppColors.tone(0xFFFED7AA)
                                        : AppColors.primary.withValues(
                                            alpha: 0.28,
                                          ),
                                  ),
                                ),
                                child: Text(
                                  b.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                    color: b.highlight
                                        ? AppColors.inkTone(0xFF9A3412)
                                        : AppColors.primary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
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
}

Widget _listingBadge(String text, Color bg, Color fg) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: fg.withValues(alpha: 0.2)),
    ),
    child: Text(
      text,
      style: TextStyle(color: fg, fontSize: 10, fontWeight: FontWeight.w800),
    ),
  );
}

final class HospitalSavingsPanel extends StatelessWidget {
  const HospitalSavingsPanel({
    super.key,
    required this.item,
    this.compact = false,
  });

  final Map<String, dynamic>? item;
  final bool compact;

  String _shortLabel(String label) {
    if (!compact) return label;
    return label;
  }

  @override
  Widget build(BuildContext context) {
    final tiers = hospitalSavingsTiers(item);
    if (tiers.isEmpty) return const SizedBox.shrink();

    return Row(
      children: [
        for (var i = 0; i < tiers.length; i++) ...[
          if (i > 0) SizedBox(width: compact ? 3 : 5),
          Expanded(
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: 2,
                vertical: compact ? 3 : 5,
              ),
              decoration: BoxDecoration(
                color: AppColors.primaryTint,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.28),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${tiers[i].pct.toStringAsFixed(0)}%',
                    style: TextStyle(
                      fontSize: compact ? 11 : 12,
                      fontWeight: FontWeight.w700,
                      height: 1.05,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    _shortLabel(tiers[i].label).toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: compact ? 8 : 9,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.1,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

final class HospitalCatalogCard extends StatelessWidget {
  const HospitalCatalogCard({
    super.key,
    required this.title,
    this.subtitle,
    this.address,
    this.area,
    this.phone,
    this.imageUrl,
    this.isNetwork = false,
    this.branchCount,
    this.savingsItem,
    this.ctaLabel = 'View hospital',
    this.onTap,
    this.padded = true,
    this.distanceLabel,
  });

  final String title;
  final String? subtitle;

  /// Nearby-search fallback only: `1.6 km from Safilguda`.
  final String? distanceLabel;
  final String? address;
  final String? area;
  final String? phone;
  final String? imageUrl;
  final bool isNetwork;
  final int? branchCount;
  final Map<String, dynamic>? savingsItem;
  final String ctaLabel;
  final VoidCallback? onTap;
  final bool padded;

  @override
  Widget build(BuildContext context) {
    if (!padded) return _buildGrid(context);

    final resolvedImage = resolveMediaUrl(imageUrl);
    final multi = isNetwork && (branchCount ?? 0) > 1;
    final hasSavings = hospitalSavingsTiers(savingsItem).isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.divider),
              boxShadow: AppShadows.card,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppRadius.lg),
                  ),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ColoredBox(
                          color: AppColors.primary.withValues(alpha: 0.08),
                          child: resolvedImage.isEmpty
                              ? Icon(
                                  Icons.apartment,
                                  color: AppColors.primary,
                                  size: 40,
                                )
                              : NetworkMediaImage(
                                  url: resolvedImage,
                                  fit: BoxFit.cover,
                                  placeholderIcon: Icons.apartment,
                                  backgroundColor: AppColors.primary.withValues(
                                    alpha: 0.08,
                                  ),
                                ),
                        ),
                        Positioned(
                          top: 8,
                          right: 8,
                          child: _listingBadge(
                            multi ? 'Hospital network' : 'Hospital',
                            AppColors.primaryTint,
                            AppColors.primary,
                          ),
                        ),
                        if (multi)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              color: AppColors.primary,
                              child: Text(
                                '${branchCount!} locations',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        softWrap: false,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (distanceLabel != null) ...[
                        const SizedBox(height: 4),
                        NearbyDistanceLine(distanceLabel!),
                      ],
                      if (hasSavings) ...[
                        const SizedBox(height: 10),
                        HospitalSavingsPanel(item: savingsItem),
                        const SizedBox(height: 8),
                      ] else ...[
                        if (area != null && area!.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Icon(
                                Icons.place_outlined,
                                size: 14,
                                color: AppColors.primaryBlue,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  area!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (address != null && address!.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.location_on_outlined,
                                size: 14,
                                color: AppColors.textMuted,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  address!,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 12.5,
                                    height: 1.3,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ] else if (subtitle != null &&
                            subtitle!.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            subtitle!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ],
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

  Widget _buildGrid(BuildContext context) {
    final resolvedImage = resolveMediaUrl(imageUrl);
    final multi = isNetwork && (branchCount ?? 0) > 1;
    final hasSavings = hospitalSavingsTiers(savingsItem).isNotEmpty;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final locationLine = [
      if (area != null && area!.trim().isNotEmpty) area!.trim(),
      if (address != null && address!.trim().isNotEmpty) address!.trim(),
    ].join(' · ');
    final detailLine = subtitle?.trim().isNotEmpty == true
        ? subtitle!.trim()
        : (locationLine.isNotEmpty ? locationLine : null);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        boxShadow: AppShadows.soft,
      ),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.xl),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    child: AspectRatio(
                      aspectRatio: 4 / 3,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ColoredBox(
                            color: AppColors.primaryTint,
                            child: resolvedImage.isEmpty
                                ? Icon(
                                    Icons.apartment_rounded,
                                    color: AppColors.primary.withValues(
                                      alpha: 0.65,
                                    ),
                                    size: 36,
                                  )
                                : NetworkMediaImage(
                                    url: resolvedImage,
                                    fit: BoxFit.cover,
                                    alignment: Alignment.center,
                                    memCacheWidth: (240 * dpr).round(),
                                    placeholderIcon: Icons.apartment_rounded,
                                    backgroundColor: AppColors.primaryTint,
                                  ),
                          ),
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Color(0x00000000),
                                  Color(0x00000000),
                                  Color(0x550F172A),
                                ],
                                stops: [0.0, 0.55, 1.0],
                              ),
                            ),
                          ),
                          Positioned(
                            top: 8,
                            left: 8,
                            child: _ImagePill(
                              background: AppColors.white.withValues(
                                alpha: 0.95,
                              ),
                              child: Text(
                                multi ? 'Network' : 'Hospital',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ),
                          if (multi)
                            Positioned(
                              left: 8,
                              bottom: 8,
                              child: _ImagePill(
                                background: const Color(0xE60F172A),
                                child: Text(
                                  '${branchCount!} locations',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          height: 1.2,
                          letterSpacing: -0.2,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (distanceLabel != null) ...[
                        const SizedBox(height: 4),
                        NearbyDistanceLine(distanceLabel!, fontSize: 11),
                      ],
                      if (hasSavings) ...[
                        const SizedBox(height: 8),
                        HospitalSavingsPanel(item: savingsItem, compact: true),
                      ] else if (detailLine != null) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(
                              Icons.place_outlined,
                              size: 13,
                              color: AppColors.textMuted.withValues(alpha: 0.9),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                detailLine,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppColors.textMuted,
                                  fontSize: 11,
                                  height: 1.25,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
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
}


final class EntityGridCard extends StatelessWidget {
  const EntityGridCard({
    super.key,
    required this.title,
    this.subtitle,
    this.imageUrl,
    this.icon = Icons.medical_services_outlined,
    this.accentColor,
    this.badge,
    this.onTap,
    this.imageFit = BoxFit.cover,
  });

  final String title;
  final String? subtitle;
  final String? imageUrl;
  final IconData icon;
  final Color? accentColor;
  final String? badge;
  final VoidCallback? onTap;
  final BoxFit imageFit;

  @override
  Widget build(BuildContext context) {
    final accentColor = this.accentColor ?? AppColors.primary;
    final meta = subtitle ?? badge;
    final dpr = MediaQuery.devicePixelRatioOf(context);

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 11,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: accentColor.withValues(alpha: 0.08)),
                    NetworkMediaImage(
                      url: imageUrl,
                      fit: imageFit,
                      placeholderIcon: icon,
                      backgroundColor: accentColor.withValues(alpha: 0.08),
                      memCacheWidth: (200 * dpr).round(),
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Color(0x140F172A)],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 7,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          height: 1.2,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (meta != null && meta.trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          meta,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            height: 1.25,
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
    );
  }
}

/// Tap-to-search bar — avoids TextEditingController rebuild bugs on home.
final class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.hint,
    this.onTap,
    this.readOnly = true,
    this.controller,
    this.onSubmitted,
    this.onChanged,
  });

  final String hint;
  final VoidCallback? onTap;
  final bool readOnly;
  final TextEditingController? controller;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      elevation: 0,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.divider, width: 0.8),
            boxShadow: AppShadows.soft,
          ),
          child: IgnorePointer(
            ignoring: onTap != null,
            child: TextField(
              controller: controller,
              readOnly: readOnly && onTap != null,
              onSubmitted: onSubmitted,
              onChanged: onChanged,
              style: Theme.of(context).textTheme.bodyMedium,
              decoration: InputDecoration(
                hintText: hint,
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: AppColors.primaryBlue,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 14,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final class QuickActionGrid extends StatelessWidget {
  const QuickActionGrid({super.key, required this.actions});

  final List<QuickAction> actions;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.45,
        children: [
          for (final action in actions)
            Material(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.md),
                onTap: action.onTap,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: AppColors.divider, width: 0.8),
                    boxShadow: AppShadows.soft,
                  ),
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.xs),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(AppRadius.xs),
                        ),
                        child: Icon(
                          action.icon,
                          color: AppColors.primary,
                          size: 22,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        action.label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

final class QuickAction {
  const QuickAction({
    required this.label,
    required this.icon,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final VoidCallback onTap;
}

final class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    // Visual parity with AppSectionTitle — accent bar + type hierarchy.
    return AppSectionTitle(
      title: title,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }
}

final class HomeHeroBanner extends StatelessWidget {
  const HomeHeroBanner({super.key, required this.greeting, this.subtitle});

  final String greeting;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        0,
      ),
      padding: const EdgeInsets.all(AppSpacing.md + 2),
      decoration: BoxDecoration(
        color: AppColors.primaryTint,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            greeting,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(
              subtitle!,
              style: TextStyle(color: AppColors.textMuted, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }
}

final class UpcomingAppointmentCard extends StatelessWidget {
  const UpcomingAppointmentCard({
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
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.accentGreen.withValues(alpha: 0.35),
              ),
            ),
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.accentGreen.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.event_available,
                    color: AppColors.accentGreen,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Upcoming visit',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: AppColors.accentGreen,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        doctorName,
                        style: const TextStyle(fontWeight: FontWeight.w700),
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
        ),
      ),
    );
  }
}

/// OPD is offered (or nothing says otherwise), so a missing price means the
/// hospital charges its own tariff.
bool _offersOpd(Map<String, dynamic> doctor) {
  final v = doctor['clinic_appointment'];
  return v == null || v == 1 || v == '1' || v == true;
}
