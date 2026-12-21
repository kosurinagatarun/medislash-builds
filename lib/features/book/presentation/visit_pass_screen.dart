import 'package:medislashapk/core/files/share_origin.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:medislashapk/core/config/platform_fee.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/book/data/appointment_booking_logic.dart';
import 'package:medislashapk/features/book/data/appointment_display_ref.dart';
import 'package:medislashapk/features/book/data/doctor_branch_logic.dart';
import 'package:medislashapk/features/book/data/hospital_display_title.dart';
import 'package:medislashapk/features/book/data/visit_pass_logic.dart';
import 'package:medislashapk/features/book/presentation/appointment_screens.dart';
import 'package:medislashapk/features/book/presentation/booking_widgets.dart';
import 'package:medislashapk/features/book/presentation/widgets/appointment_video_join_panel.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/shared/widgets/design/proto_icons.dart';

final class AppointmentSuccessScreen extends ConsumerStatefulWidget {
  const AppointmentSuccessScreen({super.key, required this.appointmentId});
  final String appointmentId;

  @override
  ConsumerState<AppointmentSuccessScreen> createState() => _AppointmentSuccessScreenState();
}

final class _AppointmentSuccessScreenState extends ConsumerState<AppointmentSuccessScreen> {
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    // Re-check the directions window while the pass stays open.
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  String _instructionForType(String type) {
    switch (type) {
      case 'OPD':
        return 'Visit the hospital and scan the provided QR code to instantly generate your appointment queue number';
      case 'Home Visit':
        return 'The doctor will visit you at your address on the scheduled date and time.';
      default:
        if (isZoomType(type)) {
          return 'Your video room is created after booking. Join from the appointment when the room opens.';
        }
        return 'Click join meeting when your meeting link is available.';
    }
  }

  Future<void> _addToCalendar(Map<String, dynamic> appt) async {
    if (Platform.isIOS) {
      await _addToAppleCalendar(appt);
    } else {
      await _addToGoogleCalendar(appt);
    }
  }

  Future<void> _addToGoogleCalendar(Map<String, dynamic> appt) async {
    final doctor = [
      appt['doct_f_name'],
      appt['doct_l_name'],
    ].where((e) => e != null && '$e'.trim().isNotEmpty).join(' ').trim();
    final title = 'Appointment with $doctor';
    final date = appt['date']?.toString() ?? '';
    final time = appt['time_slots']?.toString() ?? appt['time']?.toString() ?? '';
    final start = DateTime.tryParse(time.isEmpty ? date : '${date}T$time') ?? DateTime.tryParse(date) ?? DateTime.now();
    final fmt = DateFormat("yyyyMMdd'T'HHmmss'Z'");
    final stamp = fmt.format(start.toUtc());
    final uri = Uri.https('calendar.google.com', '/calendar/r/eventedit', {
      'text': title,
      'dates': '$stamp/$stamp',
      'details': 'Department: ${appt['dept_title'] ?? ''}\nType: ${appt['type'] ?? ''}',
      'location': hospitalBranchDisplayTitle(appt),
    });
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _addToAppleCalendar(Map<String, dynamic> appt) async {
    final origin = shareOrigin(context);
    final doctor = [
      appt['doct_f_name'],
      appt['doct_l_name'],
    ].where((e) => e != null && '$e'.trim().isNotEmpty).join(' ').trim();
    final title = 'Appointment with $doctor';
    final date = appt['date']?.toString() ?? '';
    final time = appt['time_slots']?.toString() ?? appt['time']?.toString() ?? '';
    final start = DateTime.tryParse(time.isEmpty ? date : '${date}T$time') ?? DateTime.tryParse(date) ?? DateTime.now();
    final stamp = DateFormat("yyyyMMdd'T'HHmmss'Z'").format(start.toUtc());
    final ics = '''
BEGIN:VCALENDAR
VERSION:2.0
BEGIN:VEVENT
SUMMARY:$title
DTSTART:$stamp
DTEND:$stamp
DESCRIPTION:Department: ${appt['dept_title'] ?? ''}\\nType: ${appt['type'] ?? ''}
LOCATION:${hospitalBranchDisplayTitle(appt)}
END:VEVENT
END:VCALENDAR
'''.trim();
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/medislash_appointment.ics');
    await file.writeAsString(ics);
    await Share.shareXFiles([XFile(file.path)], text: title, sharePositionOrigin: origin);
  }

  String _v(Map<String, dynamic> appt, List<String> keys) {
    for (final k in keys) {
      final s = appt[k]?.toString().trim() ?? '';
      if (s.isNotEmpty && s != 'null') return s;
    }
    return '';
  }

  num? _n(Map<String, dynamic> appt, List<String> keys) => num.tryParse(_v(appt, keys).replaceAll(',', ''));

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(appointmentDetailProvider(widget.appointmentId));
    final platformFee = ref.watch(appointmentPlatformFeeProvider);
    void home() => context.go(RoutePaths.home);

    Widget frame(Widget body, {Widget? bottom}) => PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) home();
          },
          child: Scaffold(
            backgroundColor: AppColors.background,
            body: DsWash(
              child: Column(children: [
                SafeArea(
                  bottom: false,
                  child: SizedBox(
                    height: 52,
                    child: NavigationToolbar(
                      middle: Semantics(header: true, child: Text("You're all set", style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700, fontSize: 17))),
                      trailing: Padding(padding: const EdgeInsets.only(right: 8), child: IconButton(tooltip: 'Home', onPressed: home, icon: AcIcon(AcIcons.house, size: 25, color: AppColors.primary))),
                    ),
                  ),
                ),
                Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: body)),
              ]),
            ),
            bottomNavigationBar: bottom ??
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 8, AppSpacing.screen, 12),
                    child: SizedBox(height: 52, child: FilledButton.icon(onPressed: home, icon: const Icon(Icons.home_outlined, size: 19), label: const Text('Back to home'))),
                  ),
                ),
          ),
        );

    return detail.when(
      loading: () => frame(const LoadingView()),
      error: (e, _) => frame(ErrorStateView(message: e.toString(), onRetry: () => ref.invalidate(appointmentDetailProvider(widget.appointmentId)))),
      data: (appt) {
        final displayRef = formatAppointmentRef(appt.isEmpty ? {'id': widget.appointmentId} : appt);
        final type = appt['type']?.toString() ?? 'OPD';
        final named = [appt['doct_f_name'] ?? appt['doctor_f_name'], appt['doct_l_name'] ?? appt['doctor_l_name']]
            .where((e) => e != null && '$e'.trim().isNotEmpty)
            .join(' ')
            .trim();
        final doctor = named.isEmpty ? _v(appt, ['doctor_name']) : (named.toLowerCase().startsWith('dr') ? named : 'Dr $named');
        final patient = [appt['patient_f_name'], appt['patient_l_name']].where((e) => e != null && '$e'.trim().isNotEmpty).join(' ').trim();
        final date = DateTime.tryParse(appt['date']?.toString() ?? '');
        final time = _v(appt, ['time_slots', 'time']);
        final start = visitStartUtc(appt);
        final clock = start == null ? time : DateFormat('h:mm a').format(start.add(const Duration(hours: 5, minutes: 30)));
        final org = _v(appt, ['organisation_name', 'clinic_organisation_name', 'hospital_name', 'clinic_name', 'clinic_title']);
        final hospital = org.isNotEmpty ? org : hospitalBranchDisplayTitle(appt);
        final homeVisit = type == 'Home Visit';
        final video = isVideoType(type);

        var original = _n(appt, ['original_fee', 'consultation_fee', 'opd_fee', 'doct_opd_fee', 'service_fee']);
        var payable = _n(appt, ['estimated_hospital_amount', 'fee_after_discount', 'payable_fee', 'discounted_fee']);
        var percent = _n(appt, ['discount_percent', 'opd_discount_percent', 'consultation_discount_percent']);
        if (original != null && payable == null && percent != null && percent > 0) payable = original * (1 - percent / 100);
        if (payable != null && original == null && percent != null && percent > 0 && percent < 100) original = payable / (1 - percent / 100);
        final savings = (original != null && payable != null) ? original - payable : _n(appt, ['savings', 'your_savings']);
        final discounts = (appt['available_discounts'] is List)
            ? (appt['available_discounts'] as List)
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .where((d) => (num.tryParse('${d['percent'] ?? 0}') ?? 0) > 0)
                .toList()
            : const <Map<String, dynamic>>[];
        final money = NumberFormat('#,##0');
        final fee = appt['medislash_platform_fee_inr'] ?? platformFee.toStringAsFixed(0);
        final support = _v(appt, ['medislash_support_phone']);

        final canDirect = !video && !homeVisit;
        final directions = canDirect
            ? (doctorBranchDirectionsUri(appt) ??
                Uri.https('www.google.com', '/maps/dir/', {'api': '1', 'destination': [hospital, _v(appt, ['clinic_address', 'address'])].where((e) => e.isNotEmpty).join(', ')}))
            : null;
        final openNow = canDirect && directionsOpen(appt, DateTime.now());
        final minutes = start?.difference(DateTime.now().toUtc()).inMinutes;
        final soon = minutes != null && minutes > 0 && minutes <= 30 ? 'Starts in $minutes min' : null;

        final extra = <(String, String)>[
          if (_v(appt, ['patient_phone', 'phone', 'patient_mobile']).isNotEmpty) ('Contact', _v(appt, ['patient_phone', 'phone', 'patient_mobile'])),
          if (_v(appt, ['clinic_address', 'address', 'branch_address']).isNotEmpty) ('Address', _v(appt, ['clinic_address', 'address', 'branch_address'])),
          if (homeVisit && _v(appt, ['visit_address']).isNotEmpty) ('Visit address', _v(appt, ['visit_address'])),
          if (_v(appt, ['dept_title', 'department']).isNotEmpty) ('Department', _v(appt, ['dept_title', 'department'])),
          ('Platform fee', '₹$fee'),
          if (original != null) ('Consultation fee', '₹${money.format(original)}'),
          if (savings != null && savings > 0) ('You save', '₹${money.format(savings)}'),
          for (final d in discounts) ('${d['label']}', '${d['percent']}% off at the hospital'),
        ];

        final share = [
          'MediSlash visit $displayRef',
          if (doctor.isNotEmpty) doctor,
          '${date == null ? appt['date'] ?? '' : DateFormat('EEEE, d MMMM').format(date)} $clock',
          if (!video && !homeVisit) hospital,
        ].join('\n');

        final pass = DsCard(
          radius: 24,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(16, 17, 14, 18),
                decoration: const BoxDecoration(
                  color: Color(0xFF2076BC),
                  image: DecorationImage(image: AssetImage('assets/design/gs_blue.webp'), fit: BoxFit.cover),
                ),
                child: Stack(children: [
                  SizedBox(
                    width: double.infinity,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(date == null ? appt['date']?.toString() ?? '' : DateFormat('EEEE, d MMMM').format(date), style: const TextStyle(color: Colors.white, fontSize: 11.5, height: 1.4, fontWeight: FontWeight.w600)),
                      Text(clock.isEmpty ? 'Time to be confirmed' : clock, style: const TextStyle(color: Colors.white, fontSize: 30, height: 1.25, fontWeight: FontWeight.w800, letterSpacing: -1)),
                      const SizedBox(height: 3),
                      Text(type == 'OPD' ? 'Hospital visit' : type, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600)),
                    ]),
                  ),
                  if (soon != null)
                    Positioned(
                      right: 0,
                      top: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Container(width: 7, height: 7, decoration: const BoxDecoration(color: Color(0xFF18B45B), shape: BoxShape.circle)),
                          const SizedBox(width: 6),
                          Text(soon, style: const TextStyle(color: Color(0xFF1C2740), fontSize: 11.5, fontWeight: FontWeight.w800)),
                        ]),
                      ),
                    ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 11, 16, 5),
                child: Column(children: [
                  if (doctor.isNotEmpty) _Row('Doctor', doctor),
                  if (patient.isNotEmpty) _Row('Patient', patient),
                  if (!homeVisit && !video && hospital.isNotEmpty) _Row('Hospital', hospital),
                ]),
              ),
              const _Tear(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 11),
                child: Column(children: [
                  _Row('Reference', displayRef),
                  if (!video) _Row('Pay at hospital', payable != null && payable > 0 ? '₹${money.format(payable)}' : 'As per hospital', strong: true),
                ]),
              ),
            ],
          ),
        );

        final body = Stack(
          children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 6, AppSpacing.screen, 24),
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: MediaQuery.disableAnimationsOf(context) ? 0 : 1, end: 0),
                  duration: const Duration(milliseconds: 520),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, child) => Transform.translate(offset: Offset(0, v * 120), child: Opacity(opacity: 1 - v, child: child)),
                  child: pass,
                ),
                const SizedBox(height: 12),
                if (!openNow && canDirect) const _Note(Icons.location_on_outlined, 'Get directions appears 30 minutes before your visit.'),
                const SizedBox(height: 1),
                DsListRow(icon: Icons.schedule_rounded, title: 'Add to calendar', subtitle: 'Get a reminder', onTap: () => _addToCalendar(appt)),
                DsListRow(icon: Icons.ios_share_rounded, tone: DsTone.green, title: 'Share with family', subtitle: 'Send the details', onTap: () => Share.share(share, sharePositionOrigin: shareOrigin(context))),
                DsListRow(icon: Icons.receipt_long_outlined, title: 'View appointment', subtitle: 'Details or cancel', divider: false, onTap: () => context.go('/appointment/${widget.appointmentId}')),
                const SizedBox(height: 10),
                _Note(Icons.info_outline_rounded, _instructionForType(type)),
                if (type == 'OPD') ...[
                  const SizedBox(height: 12),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), boxShadow: AppShadows.soft),
                      child: QrImageView(data: jsonEncode({'appointment_id': widget.appointmentId, 'date': appt['date']?.toString() ?? '', 'time': time}), version: QrVersions.auto, size: 168, backgroundColor: Colors.white),
                    ),
                  ),
                ] else if (video)
                  AppointmentVideoJoinPanel(
                    appointmentId: widget.appointmentId,
                    appointment: appt,
                    pollReadiness: isZoomType(type),
                    onRefreshAppointment: () => ref.invalidate(appointmentDetailProvider(widget.appointmentId)),
                  ),
                if (extra.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  DsCard(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    child: Column(children: [for (final r in extra) _Row(r.$1, r.$2)]),
                  ),
                ],
                if (support.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text('Questions? Call $support', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
                ],
              ],
            ),
            const Positioned.fill(child: Confetti()),
          ],
        );
        return frame(
          body,
          bottom: openNow
              ? SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 8, AppSpacing.screen, 12),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      DsButton('Get directions', arrow: false, icon: Icons.location_on_outlined, onPressed: () => launchUrl(directions!, mode: LaunchMode.externalApplication)),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: home,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.surfaceSubtle,
                            foregroundColor: AppColors.textPrimary,
                            minimumSize: const Size.fromHeight(52),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
                          ),
                          icon: const Icon(Icons.home_outlined, size: 19),
                          label: const Text('Back to home', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ]),
                  ),
                )
              : null,
        );
      },
    );
  }
}

final class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.strong = false});

  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(color: AppColors.textMuted, fontSize: 14, height: 1.43)),
          const SizedBox(width: 16),
          Expanded(child: Text(value, textAlign: TextAlign.right, style: TextStyle(color: AppColors.textPrimary, fontSize: 14, height: 1.43, fontWeight: strong ? FontWeight.w700 : FontWeight.w400))),
        ]),
      );
}

/// Dashed tear line with a notch cut into each side of the pass.
final class _Tear extends StatelessWidget {
  const _Tear();

  @override
  Widget build(BuildContext context) {
    Widget notch() => Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(color: AppColors.background, shape: BoxShape.circle, border: Border.all(color: AppColors.border)),
        );
    return ExcludeSemantics(
      child: SizedBox(
        height: 20,
        child: Stack(clipBehavior: Clip.none, children: [
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: LayoutBuilder(
                builder: (_, c) => Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [for (var i = 0; i < c.maxWidth ~/ 11; i++) SizedBox(width: 6, height: 2, child: ColoredBox(color: AppColors.disabled.withValues(alpha: 0.4)))],
                ),
              ),
            ),
          ),
          Positioned(left: -10, top: 0, child: notch()),
          Positioned(right: -10, top: 0, child: notch()),
        ]),
      ),
    );
  }
}

final class _Note extends StatelessWidget {
  const _Note(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(color: AppColors.primaryTint, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(color: AppColors.textPrimary, fontSize: 12, height: 1.4, fontWeight: FontWeight.w600))),
        ]),
      );
}
