import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:medislashapk/features/book/presentation/check_in_screen.dart';
import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/book/data/appointment_booking_logic.dart';
import 'package:medislashapk/features/book/data/appointment_display_ref.dart';
import 'package:medislashapk/features/book/data/hospital_display_title.dart';
import 'package:medislashapk/features/book/data/visit_pass_logic.dart';
import 'package:medislashapk/features/book/presentation/appointment_screens.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';

final myDiagnosticAppointmentsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final user = ref.watch(authStateProvider).user;
  if (user == null) return const [];
  final res = await ref.read(apiClientProvider).get(
        ApiEndpoints.diagnosticAppointments,
        query: {'mine': '1'},
        auth: true,
      );
  return res.listData;
});

/// Upcoming and past visits: doctors and labs together, soonest first.
final class AppointmentsHubScreen extends ConsumerStatefulWidget {
  const AppointmentsHubScreen({super.key});

  @override
  ConsumerState<AppointmentsHubScreen> createState() => _AppointmentsHubScreenState();
}

const _closed = ['completed', 'cancelled', 'rejected', 'visited', 'no_show'];

DateTime? _dateOf(Map<String, dynamic> a) => DateTime.tryParse((a['appointment_date'] ?? a['date'])?.toString() ?? '');

bool _isUpcoming(Map<String, dynamic> a, DateTime now) {
  final d = _dateOf(a);
  return d != null && !d.isBefore(DateTime(now.year, now.month, now.day)) && !_closed.contains((a['status']?.toString() ?? '').toLowerCase());
}

String _countdown(Map<String, dynamic> a) {
  final start = visitStartUtc(a);
  if (start == null) return '';
  final left = start.difference(DateTime.now().toUtc());
  if (left.isNegative) return 'Now';
  if (left.inDays > 0) return 'in ${left.inDays} day${left.inDays == 1 ? '' : 's'}';
  if (left.inHours > 0) return 'in ${left.inHours} h ${left.inMinutes % 60} m';
  return 'in ${left.inMinutes} min';
}

final class _AppointmentsHubScreenState extends ConsumerState<AppointmentsHubScreen> {
  bool _past = false;

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(authStateProvider).isLoggedIn) {
      return DsScreen(
        title: 'Appointments',
        bottom: DsButton('Log in', onPressed: () => context.push(RoutePaths.login)),
        body: const Center(child: DsMessage(icon: Icons.event_available_outlined, title: 'Log in to see your visits')),
      );
    }

    final doctors = ref.watch(appointmentsProvider);
    final labs = ref.watch(myDiagnosticAppointmentsProvider);
    Future<void> reload() async {
      ref.invalidate(appointmentsProvider);
      ref.invalidate(myDiagnosticAppointmentsProvider);
    }

    final now = DateTime.now();
    final all = <({Map<String, dynamic> row, bool lab})>[
      for (final r in doctors.valueOrNull ?? const <Map<String, dynamic>>[]) (row: r, lab: false),
      for (final r in labs.valueOrNull ?? const <Map<String, dynamic>>[]) (row: r, lab: true),
    ];
    final shown = all.where((e) => _isUpcoming(e.row, now) != _past).toList()
      ..sort((a, b) {
        final x = _dateOf(a.row) ?? DateTime(1900);
        final y = _dateOf(b.row) ?? DateTime(1900);
        final byDay = _past ? y.compareTo(x) : x.compareTo(y);
        if (byDay != 0) return byDay;
        return '${a.row['time_slots'] ?? ''}'.compareTo('${b.row['time_slots'] ?? ''}');
      });
    final next = _past ? null : shown.where((e) => !e.lab).firstOrNull;
    final rest = shown.where((e) => !identical(e.row, next?.row)).toList();
    final loading = (doctors.isLoading || labs.isLoading) && all.isEmpty;
    final failed = doctors.hasError && all.isEmpty;

    final year = (doctors.valueOrNull ?? const <Map<String, dynamic>>[]).where((a) => _dateOf(a)?.year == now.year);
    final visited = year.where((a) => ['visited', 'completed'].contains('${a['status']}'.toLowerCase())).length;
    final cancelled = year.where((a) => '${a['status']}'.toLowerCase() == 'cancelled').length;

    // Nothing booked at all: one quiet screen with the way in.
    if (!loading && !failed && !labs.isLoading && all.isEmpty) {
      return DsScreen(
        title: 'Appointments',
        onRefresh: reload,
        bottom: DsButton('Consult now', onPressed: () => context.go(RoutePaths.doctors)),
        body: const CustomScrollView(
          physics: AlwaysScrollableScrollPhysics(),
          slivers: [SliverFillRemaining(hasScrollBody: false, child: Align(alignment: Alignment(0, -0.12), child: _NoVisits()))],
        ),
      );
    }

    // The latest finished visit, for "again" and its invoice.
    final last = _past ? shown.where((e) => !e.lab && ['visited', 'completed'].contains('${e.row['status']}'.toLowerCase())).firstOrNull?.row : null;
    final billed = (doctors.valueOrNull ?? const <Map<String, dynamic>>[]).where((a) => ['visited', 'completed'].contains('${a['status']}'.toLowerCase())).toList()
      ..sort((a, b) => (_dateOf(b) ?? DateTime(1900)).compareTo(_dateOf(a) ?? DateTime(1900)));

    return DsScreen(
      title: 'Appointments',
      onRefresh: reload,
      children: [
        DsSegmented<bool>(segments: const {false: 'Upcoming', true: 'Past'}, value: _past, onChanged: (v) => setState(() => _past = v)),
        const SizedBox(height: 12),
        if (loading)
          const SizedBox(height: 300, child: LoadingView())
        else if (failed)
          ErrorStateView(message: doctors.error.toString(), onRetry: reload)
        else if (shown.isEmpty)
          DsMessage(
            icon: Icons.event_available_outlined,
            title: _past ? 'No past visits' : 'No visits planned',
            message: _past ? 'Finished and cancelled visits appear here.' : 'Book a doctor and your visit will appear here.',
            child: _past ? null : DsButton('Consult a doctor', onPressed: () => context.go(RoutePaths.doctors)),
          ),
        if (next != null) _NextVisit(next.row),
        if (rest.isNotEmpty) ...[
          if (next != null) const DsLabel('Later'),
          for (final e in rest) Padding(padding: const EdgeInsets.only(bottom: 10), child: e.lab ? _LabCard(e.row) : _VisitCard(e.row)),
        ],
        if (_past && (visited > 0 || cancelled > 0)) ...[
          const DsLabel('This year'),
          DsStats([('$visited', 'visits'), ('$cancelled', 'cancelled')]),
        ],
        if (last != null) ...[
          const SizedBox(height: 11),
          DsGroup(children: [
            DsRow(icon: Icons.medical_services_outlined, title: 'Consult again', subtitle: visitDoctor(last), onTap: () => context.push(_doctorRoute(last))),
            DsRow(icon: Icons.file_download_outlined, tone: DsTone.green, title: 'Download invoice', subtitle: visitDay(last), onTap: () => context.push('/appointment/${last['id']}/invoice')),
          ]),
        ],
        if (!loading && !_past) ...[
          const DsLabel('Quick actions'),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 86, child: ArtTile(asset: 'assets/design/art_gp.webp', label: 'Consult again', onTap: () => context.go(RoutePaths.doctors))),
            if (billed.isNotEmpty)
              SizedBox(width: 86, child: ArtTile(asset: 'assets/design/art_med.webp', label: 'Last invoice', onTap: () => context.push('/appointment/${billed.first['id']}/invoice'))),
            SizedBox(width: 86, child: ArtTile(asset: 'assets/design/art_blood.webp', label: 'Lab orders', onTap: () => context.push(RoutePaths.diagnosticOrders))),
          ]),
        ],
      ],
    );
  }
}

final class _NextVisit extends StatelessWidget {
  const _NextVisit(this.appt);

  final Map<String, dynamic> appt;

  @override
  Widget build(BuildContext context) {
    final type = appt['type']?.toString() ?? 'OPD';
    final video = isVideoType(type);
    final checkIn = canCheckIn(appt, DateTime.now());
    final directions = video ? null : visitDirections(appt);
    final left = _countdown(appt);
    final place = hospitalBranchDisplayTitle(appt);
    final id = '${appt['id']}';

    Widget button(String label, IconData icon, VoidCallback onTap, {bool solid = true}) => Expanded(
          child: FilledButton.icon(
            onPressed: onTap,
            icon: Icon(icon, size: 16),
            label: Text(label, style: const TextStyle(fontSize: 12.5)),
            style: FilledButton.styleFrom(
              backgroundColor: solid ? Colors.white : Colors.white24,
              foregroundColor: solid ? const Color(0xFF14528F) : Colors.white,
              minimumSize: const Size(48, 40),
            ),
          ),
        );

    return DsGradientPanel(
      padding: const EdgeInsets.all(14),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => context.push('/appointment/$id'),
          child: Column(children: [
            Row(children: [
              const Icon(Icons.circle, size: 8, color: Color(0xFF8BF0C5)),
              const SizedBox(width: 6),
              const Expanded(child: Text('Your next visit', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700))),
              if (left.isNotEmpty) DsPill(left, background: Colors.white, foreground: const Color(0xFF14528F)),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              VisitPhoto(visitPhoto(appt), size: 66),
              const SizedBox(width: 13),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(visitDoctor(appt), style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w700)),
                  Text('${visitDay(appt)} · ${visitClock(appt)}', style: const TextStyle(color: Colors.white, fontSize: 12)),
                  Text(video ? type : (place == 'Hospital' ? '' : place), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12)),
                ]),
              ),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              if (video)
                button('Join call', Icons.videocam_outlined, () => context.push(RoutePaths.appointmentVideoCallPath(id)))
              else if (checkIn)
                button('Check in', Icons.check_rounded, () => context.push('/appointment/$id/check-in'))
              else
                button('View visit', Icons.event_note_outlined, () => context.push('/appointment/$id')),
              if (directions != null) ...[
                const SizedBox(width: 8),
                button('Directions', Icons.location_on_outlined, () => launchUrl(directions, mode: LaunchMode.externalApplication), solid: false),
              ],
            ]),
          ]),
        ),
      ),
    );
  }
}

final class _VisitCard extends StatelessWidget {
  const _VisitCard(this.appt);

  final Map<String, dynamic> appt;

  @override
  Widget build(BuildContext context) {
    final status = appt['status']?.toString() ?? '';
    final type = appt['type']?.toString() ?? '';
    final video = isVideoType(type);
    final confirmed = status.toLowerCase() == 'confirmed';
    return DsCard(
      radius: 20,
      padding: const EdgeInsets.all(16),
      onTap: () => context.push('/appointment/${appt['id']}'),
      child: Row(children: [
        VisitPhoto(visitPhoto(appt), size: 64, height: 72),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(visitDoctor(appt), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textPrimary, fontSize: 15.5, height: 1.42, fontWeight: FontWeight.w700, letterSpacing: -0.25)),
            Text('${visitDay(appt)} · ${visitClock(appt)}', style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, height: 1.44)),
            const SizedBox(height: 7),
            Wrap(spacing: 6, runSpacing: 4, children: [
              if (status.isNotEmpty && !(video && confirmed)) DsTag(status, tone: visitStatusTone(status)),
              if (video) const DsTag('Video call', tone: DsTone.blue) else if (type.isNotEmpty && type != 'OPD') DsTag(type, tone: type == 'Emergency' ? DsTone.danger : DsTone.blue),
            ]),
          ]),
        ),
      ]),
    );
  }
}

String _doctorRoute(Map<String, dynamic> a) {
  final id = (a['doct_id'] ?? a['doctor_user_id'])?.toString() ?? '';
  return id.isEmpty ? RoutePaths.doctors : '/doctor/$id';
}

/// Shown when there is no visit of any kind yet.
final class _NoVisits extends StatelessWidget {
  const _NoVisits();

  @override
  Widget build(BuildContext context) {
    const art = AssetImage('assets/design/art_gp.webp');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 34),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          width: 150,
          height: 140,
          child: Stack(fit: StackFit.expand, children: [
            Transform.translate(
              offset: const Offset(0, 16),
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 11, sigmaY: 11),
                child: const Image(image: art, color: Color(0x332A3C5E), colorBlendMode: BlendMode.srcIn, excludeFromSemantics: true),
              ),
            ),
            const Image(image: art, excludeFromSemantics: true),
          ]),
        ),
        const SizedBox(height: 20),
        Text('No appointments yet', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textPrimary, fontSize: 23, height: 1.15, fontWeight: FontWeight.w700, letterSpacing: -0.6)),
        const SizedBox(height: 8),
        Text('Your upcoming visits will appear here.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textMuted, fontSize: 14, height: 1.45)),
      ]),
    );
  }
}

final class _LabCard extends StatelessWidget {
  const _LabCard(this.appt);

  final Map<String, dynamic> appt;

  @override
  Widget build(BuildContext context) {
    final dc = appt['diagnostic_centre'] ?? appt['diagnosticCentre'];
    final lab = (dc is Map ? (dc['name'] ?? dc['centre_name'])?.toString() : null) ?? appt['diagnostic_centre_name']?.toString() ?? appt['centre_name']?.toString() ?? 'Diagnostic lab';
    final status = appt['status']?.toString() ?? '';
    final slot = (appt['time_slot'] ?? appt['slot'] ?? appt['time_slots'])?.toString() ?? '';
    final date = _dateOf(appt);
    final otp = appt['collection_otp']?.toString().trim() ?? '';
    final order = '${appt['diagnostic_order_id'] ?? (appt['diagnostic_order'] is Map ? appt['diagnostic_order']['id'] : '') ?? ''}';
    return DsCard(
      radius: 20,
      padding: const EdgeInsets.all(12),
      onTap: () => context.push(order.isNotEmpty ? '/diagnostics/orders/$order' : '/diagnostics/appointments/${appt['id']}'),
      child: Row(children: [
        const DsIconTile(Icons.science_outlined, tone: DsTone.green, size: 58),
        const SizedBox(width: 13),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(lab, style: TextStyle(color: AppColors.textPrimary, fontSize: 14, fontWeight: FontWeight.w700)),
            Text([if (date != null) DateFormat('EEE, d MMM').format(date), slot, formatDiagnosticBookingRef(appt)].where((e) => e.isNotEmpty).join(' · '), style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
            const SizedBox(height: 5),
            Wrap(spacing: 6, runSpacing: 4, children: [
              if (status.isNotEmpty) DsTag(status == 'no_show' ? 'No show' : '${status[0].toUpperCase()}${status.substring(1)}', tone: visitStatusTone(status)),
              if (otp.isNotEmpty) DsTag('OTP $otp', tone: DsTone.blue),
            ]),
          ]),
        ),
        Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
      ]),
    );
  }
}
