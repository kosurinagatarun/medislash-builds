import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:medislashapk/core/location/selected_city_provider.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/book/data/doctor_catalog_logic.dart';
import 'package:medislashapk/features/book/data/doctor_rating_display.dart';
import 'package:medislashapk/features/book/presentation/doctor_comparison.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds.dart';
import 'package:medislashapk/shared/widgets/network_media_image.dart';

String _money(double v) => v.round().toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');

String _place(Map<String, dynamic> d) => doctorClinicTitle(d) ?? d['city_title']?.toString() ?? '';

void openDoctor(BuildContext context, Map<String, dynamic> d) => context.push('/doctor/${doctorRouteSegment(d)}');

void consultDoctor(BuildContext context, Map<String, dynamic> d) => context.push('/book-appointment?doctorId=${doctorRouteSegment(d)}');

/// Outlined squares = not added; filled blue = added.
final class CompareButton extends ConsumerWidget {
  const CompareButton({super.key, required this.doctor, this.showLabel = false});

  final Map<String, dynamic> doctor;
  final bool showLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(doctorComparisonProvider);
    final notifier = ref.read(doctorComparisonProvider.notifier);
    final selected = notifier.contains(doctor);
    void toggle() {
      final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
      if (selected) {
        notifier.remove(doctor);
        return;
      }
      final refused = notifier.add(doctor);
      if (refused != null) messenger.showSnackBar(SnackBar(content: Text(refused)));
    }

    final box = AnimatedContainer(
      duration: AppMotion.fast,
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: selected ? AppColors.action : AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: selected ? AppColors.action : AppColors.tone(0xFFE2E6EF), width: 1.2),
        boxShadow: selected ? null : AppShadows.soft,
      ),
      child: CustomPaint(painter: _CompareGlyph(selected ? Colors.white : AppColors.textMuted, selected)),
    );
    return Semantics(
      button: true,
      toggled: selected,
      label: selected ? 'Remove from compare' : 'Add to compare',
      excludeSemantics: true,
      onTap: toggle,
      child: InkWell(
        onTap: toggle,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            box,
            if (showLabel) ...[
              const SizedBox(width: 7),
              Text('Compare', style: TextStyle(color: AppColors.inkTone(0xFF344054), fontSize: 11.5, fontWeight: FontWeight.w600)),
            ],
          ]),
        ),
      ),
    );
  }
}

final class _CompareGlyph extends CustomPainter {
  const _CompareGlyph(this.color, this.filled);

  final Color color;
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    final o = Offset(size.width / 2 - 9, size.height / 2 - 9);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7;
    final back = RRect.fromRectAndRadius(o & const Size(12, 12), const Radius.circular(3.5));
    final front = RRect.fromRectAndRadius((o + const Offset(6, 6)) & const Size(12, 12), const Radius.circular(3.5));
    if (filled) canvas.drawRRect(back, Paint()..color = color.withValues(alpha: 0.55));
    canvas.drawRRect(back, stroke);
    if (filled) canvas.drawRRect(front, Paint()..color = color);
    canvas.drawRRect(front, stroke);
  }

  @override
  bool shouldRepaint(_CompareGlyph old) => old.color != color || old.filled != filled;
}

/// Doctor photo on the pale blue panel.
final class DoctorPhoto extends StatelessWidget {
  const DoctorPhoto({super.key, required this.doctor, required this.cacheWidth});

  final Map<String, dynamic> doctor;
  final int cacheWidth;

  @override
  Widget build(BuildContext context) {
    final image = NetworkMediaImage(
      url: entityImageUrl(doctor),
      fit: BoxFit.cover,
      alignment: Alignment.topCenter,
      placeholderIcon: Icons.person_outline,
      backgroundColor: AppColors.primaryTint,
      memCacheWidth: cacheWidth,
    );
    if (AppColors.dark) return image;
    // Pale panel: multiplying tints the white studio backgrounds and leaves faces as they are.
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFDDEEFC), Color(0xFFEDF6FD)]),
        backgroundBlendMode: BlendMode.multiply,
      ),
      child: image,
    );
  }
}

final class _Fact extends StatelessWidget {
  const _Fact({required this.value, required this.label, required this.tint, this.struck});

  final String value;
  final String label;
  final Color tint;
  final String? struck;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [tint, Color.lerp(tint, AppColors.surface, 0.35)!]),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: value, style: TextStyle(color: AppColors.textPrimary, fontSize: 16, height: 1.4, fontWeight: FontWeight.w700, letterSpacing: -0.4)),
                  if (struck != null) TextSpan(text: ' $struck', style: TextStyle(color: AppColors.textMuted, fontSize: 10.5, fontWeight: FontWeight.w500, decoration: TextDecoration.lineThrough)),
                ]),
                maxLines: 1,
              ),
            ),
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(label, maxLines: 1, style: TextStyle(color: AppColors.inkTone(0xFF566079), fontSize: 10.5, height: 1.4))),
          ],
        ),
      );
}

({Widget fee, Widget experience}) _facts(Map<String, dynamic> d) {
  final fee = doctorOpdFee(d);
  final pct = doctorOpdDiscountPercent(d);
  final years = doctorExperienceYears(d);
  return (
    fee: fee > 0
        ? _Fact(value: '₹${_money(doctorDiscountedOpdFee(d))}', struck: pct > 0 ? '₹${_money(fee)}' : null, label: 'Visit fee', tint: AppColors.secondaryTint)
        : _Fact(value: 'At hospital', label: 'Visit fee', tint: AppColors.secondaryTint),
    experience: _Fact(value: years > 0 ? '$years yrs' : '—', label: 'Experience', tint: AppColors.primaryTint),
  );
}

Widget _consult(BuildContext context, Map<String, dynamic> d, {bool wide = false}) {
  final paused = doctorStopBooking(d);
  return FilledButton(
    onPressed: paused ? null : () => consultDoctor(context, d),
    style: FilledButton.styleFrom(
      minimumSize: Size(wide ? double.infinity : 99, 38),
      padding: const EdgeInsets.symmetric(horizontal: 13),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    child: FittedBox(child: Text(paused ? 'Paused' : 'Consult now', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700))),
  );
}

String? _rating(Map<String, dynamic> d) {
  final r = doctorDisplayRating(d);
  return r.isPlaceholder ? null : '★ ${r.rating.toStringAsFixed(1)} (${r.reviewCount})';
}

final class DoctorListCard extends StatelessWidget {
  const DoctorListCard({super.key, required this.doctor, this.note});

  final Map<String, dynamic> doctor;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final pct = doctorOpdDiscountPercent(doctor);
    final facts = _facts(doctor);
    final rating = _rating(doctor);
    final scale = MediaQuery.textScalerOf(context);
    return DsCard(
      radius: 24,
      onTap: () => openDoctor(context, doctor),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(borderRadius: BorderRadius.circular(18), child: SizedBox(width: 108, height: 142, child: DoctorPhoto(doctor: doctor, cacheWidth: 340))),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 3),
                      SizedBox(
                        height: scale.scale(24),
                        child: Row(children: [
                          Expanded(
                            child: Text(doctor['department_name']?.toString() ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.primary, fontSize: 12, fontWeight: FontWeight.w600)),
                          ),
                          if (pct > 0 && doctorOpdFee(doctor) > 0) DsPill('${pct.round()}% off'),
                        ]),
                      ),
                      const SizedBox(height: 2),
                      Text(doctorDisplayName(doctor), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textPrimary, fontSize: 16.5, height: 1.18, fontWeight: FontWeight.w700, letterSpacing: -0.4)),
                      const SizedBox(height: 4),
                      Row(children: [
                        if (_place(doctor).isNotEmpty) ...[Icon(Icons.location_on_outlined, size: 13, color: AppColors.textMuted), const SizedBox(width: 3)],
                        Expanded(child: Text([_place(doctor), if (rating != null) rating].where((e) => e.isNotEmpty).join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textMuted, fontSize: 12, height: 1.4))),
                      ]),
                      const SizedBox(height: 10),
                      Row(children: [Expanded(flex: 104, child: facts.fee), const SizedBox(width: 6), Expanded(flex: 84, child: facts.experience)]),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: AppColors.border),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 3),
            child: Row(children: [
              Expanded(
                child: note == null && visitDays(doctor).isNotEmpty
                    ? VisitDayDots(visitDays(doctor))
                    : Text(note ?? 'Timings on profile', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.disabled, fontSize: 11)),
              ),
              CompareButton(doctor: doctor, showLabel: true),
              const SizedBox(width: 9),
              _consult(context, doctor),
            ]),
          ),
        ],
      ),
    );
  }
}

final class DoctorGridCard extends StatelessWidget {
  const DoctorGridCard({super.key, required this.doctor, this.note});

  final Map<String, dynamic> doctor;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final pct = doctorOpdDiscountPercent(doctor);
    final facts = _facts(doctor);
    return DsCard(
      radius: 20,
      onTap: () => openDoctor(context, doctor),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(7, 7, 7, 0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: SizedBox(
                height: 128,
                child: Stack(fit: StackFit.expand, children: [
                  DoctorPhoto(doctor: doctor, cacheWidth: 420),
                  if (pct > 0 && doctorOpdFee(doctor) > 0)
                    Positioned(left: 6, bottom: 6, child: DsPill('${pct.round()}% off', background: Colors.white, foreground: const Color(0xFF157352))),
                ]),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(9, 8, 9, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(doctor['department_name']?.toString() ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.primary, fontSize: 11, fontWeight: FontWeight.w600)),
                Text(doctorDisplayName(doctor), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textPrimary, fontSize: 13.5, height: 1.22, fontWeight: FontWeight.w700)),
                Text(note ?? _place(doctor), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textMuted, fontSize: 10.5)),
              ],
            ),
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.fromLTRB(7, 8, 7, 7),
            child: Row(children: [Expanded(flex: 6, child: facts.fee), const SizedBox(width: 4), Expanded(flex: 5, child: facts.experience)]),
          ),
          Divider(color: AppColors.border),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 2, 8, 2),
            child: Row(children: [CompareButton(doctor: doctor), const SizedBox(width: 7), Expanded(child: _consult(context, doctor, wide: true))]),
          ),
        ],
      ),
    );
  }
}

/// Floating "N selected" bar shown while doctors are picked for comparison.
final class CompareBar extends ConsumerWidget {
  const CompareBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(doctorComparisonProvider);
    if (list.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: DsCard(
        radius: 20,
        padding: const EdgeInsets.fromLTRB(14, 9, 9, 9),
        child: Row(children: [
          SizedBox(
            width: 30.0 + 22 * (list.length - 1),
            height: 34,
            child: Stack(children: [
              for (var i = 0; i < list.length; i++)
                Positioned(
                  left: 22.0 * i,
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.surface, width: 2)),
                    child: ClipOval(child: DoctorPhoto(doctor: list[i], cacheWidth: 100)),
                  ),
                ),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('${list.length} selected', style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700, fontSize: 13.5)),
              Text(list.first['department_name']?.toString() ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
            ]),
          ),
          IconButton(tooltip: 'Clear comparison', onPressed: () => ref.read(doctorComparisonProvider.notifier).clear(), icon: const Icon(Icons.close_rounded, size: 19)),
          FilledButton(
            onPressed: () => context.push(RoutePaths.compareDoctors),
            style: FilledButton.styleFrom(minimumSize: const Size(48, 40), padding: const EdgeInsets.symmetric(horizontal: 16)),
            child: const Text('Compare', style: TextStyle(fontSize: 13)),
          ),
        ]),
      ),
    );
  }
}

const _week = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];

/// M T W T F S, filled on days with published times.
final class VisitDayDots extends StatelessWidget {
  const VisitDayDots(this.days, {super.key});

  final List<String> days;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Visit days: ${days.join(', ')}',
        excludeSemantics: true,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(children: [
            for (final d in _week)
              Container(
                width: 17,
                height: 17,
                margin: const EdgeInsets.only(right: 3),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: days.contains(d) ? AppColors.secondaryTint : AppColors.surfaceSubtle, shape: BoxShape.circle),
                child: Text(d[0], style: TextStyle(color: days.contains(d) ? AppColors.success : AppColors.disabled, fontSize: 9, fontWeight: FontWeight.w700)),
              ),
          ]),
        ),
      );
}
