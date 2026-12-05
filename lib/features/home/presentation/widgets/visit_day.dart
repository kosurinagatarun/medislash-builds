import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:medislashapk/features/book/presentation/check_in_screen.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/book/data/doctor_branch_logic.dart';
import 'package:medislashapk/features/book/data/hospital_display_title.dart';
import 'package:medislashapk/features/book/data/visit_pass_logic.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/shared/widgets/network_media_image.dart';

const _ist = Duration(hours: 5, minutes: 30);

String _text(Map<String, dynamic> a, List<String> keys) {
  for (final k in keys) {
    final s = a[k]?.toString().trim() ?? '';
    if (s.isNotEmpty && s != 'null') return s;
  }
  return '';
}

num? _number(Map<String, dynamic> a, List<String> keys) => num.tryParse(_text(a, keys).replaceAll(',', ''));

/// The soonest visit that is still ahead (or running), or null.
Map<String, dynamic>? nextVisit(List<Map<String, dynamic>> appointments, DateTime now) {
  Map<String, dynamic>? best;
  DateTime? bestStart;
  for (final a in appointments) {
    final status = (a['status']?.toString() ?? '').toLowerCase();
    if (const ['cancelled', 'canceled', 'rejected', 'completed', 'visited'].contains(status)) continue;
    final start = visitStartUtc(a);
    if (start == null || !now.toUtc().isBefore(start.add(kVisitLength))) continue;
    if (bestStart == null || start.isBefore(bestStart)) {
      best = a;
      bestStart = start;
    }
  }
  return best;
}

/// Calendar days from [now] to the visit, both read in India time.
int _daysAway(DateTime startUtc, DateTime now) {
  final a = startUtc.add(_ist);
  final b = now.toUtc().add(_ist);
  return DateTime.utc(a.year, a.month, a.day).difference(DateTime.utc(b.year, b.month, b.day)).inDays;
}

bool visitIsToday(Map<String, dynamic> appt, DateTime now) {
  final start = visitStartUtc(appt);
  return start != null && _daysAway(start, now) == 0;
}

String visitClock(DateTime startUtc) => DateFormat('h:mm a').format(startUtc.add(_ist));

/// "Today 10:30 AM", "Tomorrow 9:00 AM" or "Tue, 8 Dec 4:00 PM".
String visitWhen(Map<String, dynamic> appt, DateTime now) {
  final start = visitStartUtc(appt);
  if (start == null) return '${appt['date'] ?? ''} ${appt['time_slots'] ?? appt['time'] ?? ''}'.trim();
  final day = switch (_daysAway(start, now)) {
    0 => 'Today',
    1 => 'Tomorrow',
    _ => DateFormat('EEE, d MMM').format(start.add(_ist)),
  };
  return '$day ${visitClock(start)}';
}

String homeVisitDoctor(Map<String, dynamic> appt) {
  final parts = [appt['doct_f_name'] ?? appt['doctor_f_name'], appt['doct_l_name'] ?? appt['doctor_l_name']]
      .where((e) => (e?.toString().trim() ?? '').isNotEmpty)
      .join(' ')
      .trim();
  final name = parts.isEmpty ? _text(appt, ['doctor_name']) : parts;
  if (name.isEmpty) return 'Upcoming appointment';
  return name.toLowerCase().startsWith('dr') ? name : 'Dr. $name';
}

/// Home on the day of a visit: the visit first, then what to do today.
final class VisitDayHome extends StatefulWidget {
  const VisitDayHome({super.key, required this.name, required this.appointment, required this.onShowHome, this.clock});

  final String name;
  final Map<String, dynamic> appointment;
  final VoidCallback onShowHome;

  /// Fixed time for tests.
  final DateTime? clock;

  @override
  State<VisitDayHome> createState() => _VisitDayHomeState();
}

final class _VisitDayHomeState extends State<VisitDayHome> {
  Timer? _minute;

  @override
  void initState() {
    super.initState();
    _minute = Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _minute?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.appointment;
    final now = widget.clock ?? DateTime.now();
    final start = visitStartUtc(a)!;
    final clock = visitClock(start);
    final minutes = (start.difference(now.toUtc()).inSeconds / 60).ceil();
    final countdown = minutes <= 0 ? 'now' : (minutes < 60 ? 'in $minutes m' : 'in ${minutes ~/ 60} h ${minutes % 60} m');
    final type = _text(a, ['type']).isEmpty ? 'OPD' : _text(a, ['type']);
    final video = type.toLowerCase().contains('video') || type.toLowerCase().contains('zoom');
    final homeVisit = type == 'Home Visit';
    final atHospital = !video && !homeVisit;
    final title = hospitalBranchDisplayTitle(a);
    final hospital = title == 'Hospital' ? _text(a, ['organisation_name', 'hospital_name', 'clinic_name']) : title;
    final address = _text(a, ['clinic_address', 'clinics_address', 'address']);
    final place = video ? 'Video call' : (homeVisit ? 'Home visit' : hospital);
    final directions = !atHospital || (hospital.isEmpty && address.isEmpty)
        ? null
        : (doctorBranchDirectionsUri(a) ?? Uri.https('www.google.com', '/maps/dir/', {'api': '1', 'destination': [hospital, address].where((e) => e.isNotEmpty).join(', ')}));
    final checkIn = canCheckIn(a, DateTime.now());
    final image = resolveMediaUrl(_text(a, ['doct_image', 'doctor_image', 'image']));
    final id = '${a['id']}';

    var fee = _number(a, ['original_fee', 'consultation_fee', 'opd_fee', 'doct_opd_fee', 'service_fee']);
    var pay = _number(a, ['estimated_hospital_amount', 'fee_after_discount', 'payable_fee', 'discounted_fee']);
    final percent = _number(a, ['discount_percent', 'opd_discount_percent', 'consultation_discount_percent']);
    if (fee != null && pay == null && percent != null && percent > 0) pay = fee * (1 - percent / 100);
    final saved = fee != null && pay != null ? fee - pay : null;
    final money = NumberFormat('#,##0');
    final phone = _text(a, ['medislash_support_phone']);

    void open(Uri uri) => launchUrl(uri, mode: LaunchMode.externalApplication);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(AppSpacing.screen, MediaQuery.paddingOf(context).top + 11, AppSpacing.screen, 24),
      children: [
        Semantics(
          header: true,
          child: Text(widget.name.isEmpty ? 'Hello' : 'Hello, ${widget.name}',
              style: TextStyle(color: AppColors.textPrimary, fontSize: 28, height: 1.15, fontWeight: FontWeight.w700, letterSpacing: -0.6)),
        ),
        Text('Your visit is today.', style: TextStyle(color: AppColors.textMuted, fontSize: 14, height: 1.43)),
        const SizedBox(height: 15),
        DecoratedBox(
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), boxShadow: AppShadows.soft),
          child: Material(
            borderRadius: BorderRadius.circular(24),
            clipBehavior: Clip.antiAlias,
            color: AppColors.surface,
            child: Ink(
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [AppColors.primaryTint, AppColors.secondaryTint]),
              ),
              child: InkWell(
                onTap: () => context.push(RoutePaths.appointmentDetailPath(id)),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text('Today · $clock', style: TextStyle(color: AppColors.success, fontSize: 12, fontWeight: FontWeight.w700))),
                          Text(countdown, style: TextStyle(color: AppColors.success, fontSize: 12, fontWeight: FontWeight.w700)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: SizedBox(
                              width: 52,
                              height: 56,
                              child: NetworkMediaImage(url: image, fit: BoxFit.cover, alignment: Alignment.topCenter, placeholderIcon: Icons.person_outline, backgroundColor: AppColors.surface),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(homeVisitDoctor(a), style: TextStyle(color: AppColors.textPrimary, fontSize: 16, fontWeight: FontWeight.w700)),
                                if (place.isNotEmpty) Text(place, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          if (directions != null) ...[
                            Expanded(child: _CardButton(icon: Icons.directions_outlined, label: 'Directions', onTap: () => open(directions))),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: _CardButton(
                              icon: Icons.check_rounded,
                              label: checkIn ? 'Check in' : 'View visit',
                              filled: true,
                              onTap: () => context.push(checkIn ? '/appointment/$id/check-in' : RoutePaths.appointmentDetailPath(id)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 21),
        Semantics(header: true, child: Text('Bring along', style: TextStyle(color: AppColors.textPrimary, fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.25))),
        const SizedBox(height: 3),
        DsListRow(icon: Icons.description_outlined, title: 'Recent reports', subtitle: 'From your health records', onTap: () => context.push(RoutePaths.healthRecords)),
        DsListRow(icon: Icons.medication_outlined, tone: DsTone.green, title: 'Current medicines', subtitle: 'Or your last prescription', onTap: () => context.push(RoutePaths.prescriptions)),
        const DsLabel('Today', top: 17),
        DsSteps([
          if (type.toUpperCase() == 'OPD') ('Check in at the front desk', 'Show your visit pass'),
          ('$clock ${video ? 'video call' : (homeVisit ? 'home visit' : 'consultation')}', homeVisitDoctor(a)),
          if (!video && pay != null && pay > 0) ('Pay ₹${money.format(pay)} at the hospital', saved != null && saved > 0 ? 'You save ₹${money.format(saved)}' : ''),
        ]),
        if (directions != null) ...[
          const DsLabel('Where'),
          DsGroup(children: [
            DsRow(icon: Icons.location_on_outlined, title: hospital.isEmpty ? 'Hospital' : hospital, subtitle: address.isEmpty ? 'Open in maps' : address, onTap: () => open(directions)),
          ]),
        ],
        const DsLabel('Need help?'),
        DsGroup(children: [
          if (phone.isNotEmpty)
            DsRow(icon: Icons.phone_outlined, title: 'Call MediSlash', subtitle: phone, onTap: () => open(Uri.parse('tel:$phone')))
          else
            DsRow(icon: Icons.phone_outlined, title: 'Contact MediSlash', subtitle: 'Talk to the team', onTap: () => context.push(RoutePaths.contactUs)),
          DsRow(icon: Icons.help_outline_rounded, tone: DsTone.green, title: 'Questions and answers', subtitle: 'How visits and payments work', onTap: () => context.push(RoutePaths.faq)),
        ]),
        const SizedBox(height: 12),
        Center(child: TextButton(onPressed: widget.onShowHome, child: const Text('Show all of Home', style: TextStyle(fontWeight: FontWeight.w700)))),
      ],
    );
  }
}

final class _CardButton extends StatelessWidget {
  const _CardButton({required this.icon, required this.label, required this.onTap, this.filled = false});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) => FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: filled ? AppColors.action : AppColors.surface,
          foregroundColor: filled ? Colors.white : AppColors.textPrimary,
          minimumSize: const Size(48, 42),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.standard,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, size: 17),
          const SizedBox(width: 7),
          Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700))),
        ]),
      );
}
