import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/book/presentation/doctor_cards.dart' show DoctorPhoto;
import 'package:medislashapk/shared/widgets/design/ds.dart';
import 'package:medislashapk/shared/widgets/design/proto_icons.dart';

/// Four bars that fill as the booking moves on.
final class BookingProgress extends StatelessWidget {
  const BookingProgress({super.key, required this.step, required this.labels});

  final int step;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: 'Step ${step + 1} of ${labels.length}, ${labels[step]}',
      child: Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 10),
        child: Row(children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Container(
                height: 5,
                decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(3)),
                alignment: Alignment.centerLeft,
                child: AnimatedFractionallySizedBox(
                  duration: still ? Duration.zero : const Duration(milliseconds: 420),
                  curve: AppMotion.curve,
                  widthFactor: i <= step ? 1 : 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), color: AppColors.action),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
          ],
        ]),
      ),
    );
  }
}

final class BookingDoctorCard extends StatelessWidget {
  const BookingDoctorCard({super.key, required this.doctor, required this.name, required this.place});

  final Map<String, dynamic> doctor;
  final String name;
  final String place;

  @override
  Widget build(BuildContext context) => DsCard(
        radius: 20,
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(17),
            child: SizedBox(width: 64, height: 72, child: DoctorPhoto(doctor: doctor, cacheWidth: 200)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textPrimary, fontSize: 15.5, height: 1.42, fontWeight: FontWeight.w700, letterSpacing: -0.25)),
              Text([doctor['department_name']?.toString() ?? '', place].where((e) => e.isNotEmpty).join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, height: 1.44)),
            ]),
          ),
        ]),
      );
}

/// First thing on the payment step.
final class SavingsPanel extends StatelessWidget {
  const SavingsPanel({super.key, required this.saving, required this.percent, required this.payAtHospital, this.place = ''});

  final String place;

  final double saving;
  final double percent;
  final double payAtHospital;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(18, 19, 18, 18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: const Color(0xFF1F8C68),
          image: const DecorationImage(image: AssetImage('assets/design/gs_green.webp'), fit: BoxFit.cover),
        ),
        child: Column(children: [
          const Text('You save on this consultation', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 13, height: 1.2, fontWeight: FontWeight.w600)),
          FittedBox(fit: BoxFit.scaleDown, child: Text('₹${saving.round()}', style: const TextStyle(color: Colors.white, fontSize: 54, height: 1.1, fontWeight: FontWeight.w800, letterSpacing: -2.5))),
          Text(percent > 0 && place.isNotEmpty ? '${percent.round()}% off at $place' : 'You pay ₹${payAtHospital.round()} for the visit.', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.2, fontWeight: FontWeight.w600)),
        ]),
      );
}

/// Covers the booking screen while the payment and booking calls run.
final class ConfirmingVisit extends StatelessWidget {
  const ConfirmingVisit({super.key});

  @override
  Widget build(BuildContext context) => Positioned.fill(
        child: AbsorbPointer(
          child: ColoredBox(
            color: AppColors.background.withValues(alpha: 0.96),
            child: Semantics(
              liveRegion: true,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                SizedBox(width: 54, height: 54, child: CircularProgressIndicator(strokeWidth: 4, color: AppColors.action, backgroundColor: AppColors.primaryTint)),
                const SizedBox(height: 20),
                Text('Confirming your visit', style: TextStyle(color: AppColors.textPrimary, fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('Please keep the app open.', style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
              ]),
            ),
          ),
        ),
      );
}

/// One short burst over the visit pass. Skipped when animations are turned off.
final class Confetti extends StatelessWidget {
  const Confetti({super.key});

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return const SizedBox.shrink();
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 1700),
        builder: (_, t, __) => t >= 1 ? const SizedBox.shrink() : CustomPaint(painter: _ConfettiPainter(t), size: Size.infinite),
      ),
    );
  }
}

final class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    const colours = [Color(0xFF1E75BD), Color(0xFF3BB98A), Color(0xFF4AA8EC), Color(0xFF6ADBAC)];
    final random = math.Random(7);
    for (var i = 0; i < 70; i++) {
      final angle = -math.pi / 2 + (random.nextDouble() - 0.5) * 2.4;
      final speed = 180 + random.nextDouble() * 330;
      final x = size.width / 2 + math.cos(angle) * speed * t;
      final y = 150 + math.sin(angle) * speed * t + 520 * t * t;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(random.nextDouble() * 6 + t * 9);
      canvas.drawRect(const Rect.fromLTWH(-3.5, -2, 7, 4), Paint()..color = colours[i % 4].withValues(alpha: (1 - t * t).clamp(0, 1)));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}

/// Large single-choice tile: white icon box, two lines and a radio mark.
final class RadioTile extends StatelessWidget {
  const RadioTile({super.key, required this.icon, required this.title, this.subtitle, required this.selected, required this.onTap, this.trailing, this.radio = true});

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool radio;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: AnimatedContainer(
            duration: AppMotion.fast,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: selected ? AppColors.primaryTint : AppColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: selected ? AppColors.action.withValues(alpha: 0.45) : Colors.transparent, width: 1.5),
            ),
            child: Row(children: [
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(15)),
                child: dsGlyph(icon, size: 22, stroke: 1.6, color: AppColors.primary),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: TextStyle(color: AppColors.textPrimary, fontSize: 15.5, height: 1.42, fontWeight: FontWeight.w700, letterSpacing: -0.25)),
                  if (subtitle != null && subtitle!.isNotEmpty) Text(subtitle!, style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, height: 1.44)),
                ]),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
              if (radio) ...[
                const SizedBox(width: 8),
                Container(
                  width: 21,
                  height: 21,
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: selected ? AppColors.action : AppColors.disabled, width: selected ? 6 : 1.5), color: AppColors.surface),
                ),
              ],
            ]),
          ),
        ),
      );
}

/// Key to the time buttons.
final class SlotLegend extends StatelessWidget {
  const SlotLegend({super.key});

  @override
  Widget build(BuildContext context) {
    Widget key(Color fill, Color line, String label) => Padding(
          padding: const EdgeInsets.only(right: 16),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 12, height: 12, decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(3), border: Border.all(color: line))),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
          ]),
        );
    return Wrap(children: [
      key(AppColors.action, AppColors.action, 'Selected'),
      key(AppColors.surfaceSubtle, AppColors.disabled, 'Open'),
      key(AppColors.surfaceSubtle.withValues(alpha: 0.4), AppColors.border, 'Taken'),
    ]);
  }
}
