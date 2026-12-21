import 'package:medislashapk/features/account/presentation/account_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:medislashapk/features/book/presentation/check_in_screen.dart';
import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/api/document_links.dart';
import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/book/data/appointment_booking_logic.dart';
import 'package:medislashapk/features/book/data/appointment_display_ref.dart';
import 'package:medislashapk/features/book/data/hospital_display_title.dart';
import 'package:medislashapk/features/book/data/visit_pass_logic.dart';
import 'package:medislashapk/features/book/presentation/appointment_screens.dart';
import 'package:medislashapk/features/book/presentation/visit_change_sheets.dart';
import 'package:medislashapk/features/book/presentation/widgets/appointment_video_join_panel.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/shared/widgets/network_media_image.dart';

DsTone visitStatusTone(String status) {
  final s = status.toLowerCase();
  if (s.contains('cancel') || s.contains('reject') || s.contains('no_show')) return DsTone.danger;
  if (s.contains('pending') || s.contains('reschedul')) return DsTone.warn;
  if (s.contains('visit') || s.contains('complete')) return DsTone.green;
  return s.contains('confirm') ? DsTone.green : DsTone.neutral;
}

String visitClock(Map<String, dynamic> appt) {
  final start = visitStartUtc(appt);
  if (start != null) return DateFormat('h:mm a').format(start.add(const Duration(hours: 5, minutes: 30)));
  return (appt['time_slots'] ?? appt['time'])?.toString() ?? '';
}

String visitDay(Map<String, dynamic> appt, [String pattern = 'EEE, d MMM']) {
  final d = DateTime.tryParse(appt['date']?.toString() ?? '');
  return d == null ? appt['date']?.toString() ?? '' : DateFormat(pattern).format(d);
}

String visitDoctor(Map<String, dynamic> appt) {
  final name = [appt['doct_f_name'] ?? appt['doctor_f_name'], appt['doct_l_name'] ?? appt['doctor_l_name']]
      .where((e) => e != null && '$e'.trim().isNotEmpty)
      .join(' ')
      .trim();
  if (name.isEmpty) return appt['doctor_name']?.toString() ?? 'Doctor';
  return name.toLowerCase().startsWith('dr') ? name : 'Dr $name';
}

String visitPhoto(Map<String, dynamic> appt) => resolveMediaUrl((appt['doct_image'] ?? appt['doctor_image'] ?? appt['image'])?.toString());

Uri? visitDirections(Map<String, dynamic> appt) {
  final lat = appt['clinic_latitude'] ?? appt['latitude'];
  final lng = appt['clinic_longitude'] ?? appt['longitude'];
  if (lat != null && lng != null && '$lat'.isNotEmpty && '$lng'.isNotEmpty) return Uri.parse('https://www.google.com/maps?q=$lat,$lng');
  return null;
}

final class VisitPhoto extends StatelessWidget {
  const VisitPhoto(this.url, {super.key, this.size = 58, this.height});

  final String url;
  final double size;
  final double? height;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          width: size,
          height: height ?? size,
          child: NetworkMediaImage(url: url, fit: BoxFit.cover, alignment: Alignment.topCenter, placeholderIcon: Icons.person_outline, backgroundColor: AppColors.primaryTint, memCacheWidth: 200),
        ),
      );
}

final class AppointmentDetailScreen extends ConsumerWidget {
  const AppointmentDetailScreen({super.key, required this.appointmentId});
  final String appointmentId;

  Future<void> _cancel(BuildContext context, WidgetRef ref, Map<String, dynamic> appt) async {
    final currentStatus = appt['current_cancel_req_status']?.toString().trim();
    final normalized = (currentStatus == null || currentStatus.isEmpty || currentStatus == 'null')
        ? null
        : currentStatus;
    if (normalized == 'Approved' || normalized == 'Rejected') return;

    final isDelete = normalized == 'Initiated';
    String? reason;
    bool? confirmed;
    if (isDelete) {
      confirmed = await showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      backgroundColor: AppColors.tone(0xFFF2F3F7),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.94,
        child: Column(children: [
          SizedBox(
            height: 50,
            child: NavigationToolbar(
              leading: Padding(
                padding: const EdgeInsets.only(left: 8),
                child: TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep it', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500))),
              ),
              middle: Semantics(header: true, child: Text('Withdraw request', style: TextStyle(color: AppColors.textPrimary, fontSize: 17, fontWeight: FontWeight.w700))),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 16, AppSpacing.screen, 16),
              children: [
                DsCard(
                  radius: 20,
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Your cancellation request will be deleted and the visit stays booked.',
                    style: TextStyle(color: AppColors.textPrimary, fontSize: 15, height: 1.45, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          DsBottomArea(
            child: DsButton('Withdraw request', arrow: false, onPressed: () => Navigator.pop(ctx, true)),
          ),
        ]),
      ),
    );
    } else {
      reason = await showCancelReasonSheet(context);
      confirmed = reason != null;
    }
    if (confirmed != true) return;
    try {
      final res = await ref.read(apiClientProvider).post(
            isDelete ? ApiEndpoints.deleteAppointmentCancellation : ApiEndpoints.appointmentCancellation,
            auth: true,
            data: {
              'appointment_id': appointmentId,
              'status': 'Initiated',
              if (reason != null) 'notes': reason,
            },
          );
      if (!res.isSuccessful) {
        throw ApiException(res.message ?? (isDelete ? 'Could not delete request' : 'Could not cancel'));
      }
      ref.invalidate(appointmentDetailProvider(appointmentId));
      ref.invalidate(appointmentCancelHistoryProvider(appointmentId));
      ref.invalidate(appointmentsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(isDelete ? 'Cancellation request deleted' : 'Cancellation request submitted')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _writeReview(
    BuildContext context,
    WidgetRef ref, {
    required String doctorId,
    required String patientId,
  }) async {
    var rating = 5;
    final notes = TextEditingController();
    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModal) {
            return Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(ctx).bottom + 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Doctor Rating', style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(5, (i) {
                      final filled = rating >= i + 1;
                      return IconButton(
                        onPressed: () => setModal(() => rating = i + 1),
                        icon: Icon(filled ? Icons.star : Icons.star_border, color: AppColors.warning, size: 32),
                      );
                    }),
                  ),
                  TextField(
                    controller: notes,
                    maxLines: 3,
                    decoration: dsInput(hint: 'Your review (optional)'),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Submit review'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    if (submitted != true) {
      notes.dispose();
      return;
    }
    try {
      final user = ref.read(authStateProvider).user;
      final res = await ref.read(apiClientProvider).post(
            ApiEndpoints.addDoctorReview,
            auth: true,
            data: {
              'doctor_id': doctorId,
              'points': rating,
              'description': notes.text.trim(),
              'user_id': patientId.isNotEmpty ? patientId : user?.id,
              'appointment_id': appointmentId,
            },
          );
      notes.dispose();
      if (!res.isSuccessful) throw ApiException(res.message ?? 'Could not submit review');
      ref.invalidate(appointmentDetailProvider(appointmentId));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Review submitted. Thank you!')));
      }
    } catch (e) {
      notes.dispose();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }


  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(authStateProvider.select((s) => s.isLoggedIn))) {
      return AcLoginRequired(title: 'Appointment', redirect: '/appointment/$appointmentId');
    }
    final detail = ref.watch(appointmentDetailProvider(appointmentId));
    void reload() {
      ref.invalidate(appointmentDetailProvider(appointmentId));
      ref.invalidate(appointmentInvoiceProvider(appointmentId));
      ref.invalidate(appointmentPrescriptionsProvider(appointmentId));
      ref.invalidate(appointmentPatientFilesProvider);
      ref.invalidate(appointmentCancelHistoryProvider(appointmentId));
    }
    return detail.when(
      loading: () => const DsScreen(title: 'Appointment', body: LoadingView()),
      error: (e, _) => DsScreen(title: 'Appointment', body: ErrorStateView(message: e.toString(), onRetry: reload)),
      data: (appt) {
        final displayRef = formatAppointmentRef(appt);
        final doctorName = [
          appt['doct_f_name'] ?? appt['doctor_f_name'],
          appt['doct_l_name'] ?? appt['doctor_l_name'],
        ].where((e) => e != null && '$e'.trim().isNotEmpty).join(' ').trim();
        final doctorLabel = doctorName.isEmpty
            ? (appt['doctor_name']?.toString() ?? 'Doctor')
            : (doctorName.toLowerCase().startsWith('dr') ? doctorName : 'Dr $doctorName');
        final specialization = [
          appt['doct_specialization']?.toString(),
          appt['dept_title']?.toString(),
        ].where((e) => (e ?? '').trim().isNotEmpty).join(' · ');
        final clinicTitle = hospitalBranchDisplayTitle(appt);
        final patient = [
          appt['patient_f_name'],
          appt['patient_l_name'],
        ].where((e) => e != null && '$e'.trim().isNotEmpty).join(' ').trim();
        final type = appt['type']?.toString() ?? 'OPD';
        final status = appt['status']?.toString() ?? '';
        final paymentStatus = (appt['payment_status']?.toString() ?? 'Not Paid').toUpperCase();
        final doctorId = appt['doct_id']?.toString() ?? appt['doctor_user_id']?.toString() ?? '';
        final patientId = appt['patient_id']?.toString() ?? '';
        final canCancel = ['pending', 'confirmed', 'rescheduled', 'cancelled'].contains(status.toLowerCase());
        final cancelReqStatusRaw = appt['current_cancel_req_status']?.toString().trim();
        final cancelReqStatus = (cancelReqStatusRaw == null ||
                cancelReqStatusRaw.isEmpty ||
                cancelReqStatusRaw == 'null')
            ? null
            : cancelReqStatusRaw;
        final cancelLocked = cancelReqStatus == 'Approved' || cancelReqStatus == 'Rejected';
        final showCheckIn = canCheckIn(appt, DateTime.now());
        final hasReview = (appt['submitted_doctor_review_id'] ?? '').toString().trim().isNotEmpty;
        final canReview = appt['can_submit_doctor_review'] == true ||
            (!hasReview && (status.toLowerCase() == 'visited' || status.toLowerCase() == 'completed'));
        final invoiceAsync = ref.watch(appointmentInvoiceProvider(appointmentId));
        final rxAsync = ref.watch(appointmentPrescriptionsProvider(appointmentId));
        final filesAsync = ref.watch(appointmentPatientFilesProvider(patientId));
        final cancelHistoryAsync = ref.watch(appointmentCancelHistoryProvider(appointmentId));

        final directions = visitDirections(appt);
        final video = isVideoType(type);
        final rx = rxAsync.valueOrNull ?? const <Map<String, dynamic>>[];
        final files = filesAsync.valueOrNull ?? const <Map<String, dynamic>>[];
        final invoice = invoiceAsync.valueOrNull;
        final s = status.toLowerCase();
        final stopped = s.contains('cancel') || s.contains('reject');
        final done = s.contains('visit') || s.contains('complete');
        final phone = appt['clinic_phone']?.toString() ?? '';
        final whatsapp = '${appt['clinic_whatsapp'] ?? ''}'.trim().isEmpty ? '' : '${appt['isd_code'] ?? ''}${appt['clinic_whatsapp']}';
        final email = appt['clinic_email']?.toString() ?? '';
        final ambulance = appt['clinic_ambulance_btn_enable'] == true || '${appt['clinic_ambulance_btn_enable']}' == '1' ? (appt['clinic_ambulance_number']?.toString() ?? '') : '';
        final place = clinicTitle == 'Hospital' ? '' : clinicTitle;
        final payAtHospital = num.tryParse('${appt['estimated_hospital_amount'] ?? ''}');

        final cancelLink = canCancel && !cancelLocked
            ? TextButton(
                onPressed: () => _cancel(context, ref, appt),
                child: Text(cancelReqStatus == null ? 'Cancel appointment' : 'Withdraw cancellation request', style: TextStyle(color: AppColors.error, fontWeight: FontWeight.w700)),
              )
            : null;

        return DsScreen(
          title: 'Appointment',
          onRefresh: () async => reload(),
          bottom: cancelLink == null && !showCheckIn
              ? null
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  if (cancelLink != null) cancelLink,
                  if (showCheckIn) DsButton('Check in', kind: DsButtonKind.success, onPressed: () => context.push('/appointment/$appointmentId/check-in')),
                ]),
          children: [
            DsCard(
              radius: 20,
              padding: const EdgeInsets.all(16),
              onTap: doctorId.isEmpty ? null : () => context.push('/doctor/$doctorId'),
              child: Row(children: [
                VisitPhoto(visitPhoto(appt), size: 64, height: 72),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(doctorLabel, style: TextStyle(color: AppColors.textPrimary, fontSize: 15.5, height: 1.42, fontWeight: FontWeight.w700, letterSpacing: -0.25)),
                    Text([specialization, place].where((e) => e.isNotEmpty).join(' · '), style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, height: 1.44)),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            DsCard(
              radius: 20,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 9),
              child: Column(children: [
                Row(children: [
                  Text('Status', style: TextStyle(color: AppColors.textMuted, fontSize: 14)),
                  const Spacer(),
                  DsTag(status.isEmpty ? 'Unknown' : status, tone: visitStatusTone(status)),
                ]),
                const SizedBox(height: 6),
                for (final r in [
                  ('Date', visitDay(appt, 'EEE, d MMM yyyy')),
                  ('Time', visitClock(appt)),
                  ('Type', type == 'OPD' ? 'Hospital visit' : type),
                  if (patient.isNotEmpty) ('Patient', patient),
                  if ('${appt['patient_reason'] ?? ''}'.trim().isNotEmpty) ('Reason', '${appt['patient_reason']}'.trim()),
                  ('Reference', displayRef),
                  ('Payment', paymentStatus),
                  if (type.toLowerCase().contains('home') && '${appt['visit_address'] ?? ''}'.trim().isNotEmpty) ('Visit address', '${appt['visit_address']}'),
                ])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(r.$1, style: TextStyle(color: AppColors.textMuted, fontSize: 14, height: 1.43)),
                      const SizedBox(width: 14),
                      Expanded(child: Text(r.$2, textAlign: TextAlign.right, style: TextStyle(color: AppColors.textPrimary, fontSize: 14, height: 1.43))),
                    ]),
                  ),
              ]),
            ),
            if (video) AppointmentVideoJoinPanel(appointmentId: appointmentId, appointment: appt),
            const SizedBox(height: 4),
            if (directions != null && !video)
              DsListRow(icon: Icons.directions_outlined, tone: DsTone.green, title: 'Get directions', subtitle: place, onTap: () => _openUrl('$directions')),
            if (canReschedule(appt) && cancelReqStatus == null)
              DsListRow(
                icon: Icons.schedule_rounded,
                tone: DsTone.green,
                title: 'Reschedule',
                subtitle: 'Pick another time',
                onTap: () async {
                  final moved = await showRescheduleSheet(context, appt);
                  if (!moved || !context.mounted) return;
                  reload();
                  ref.invalidate(appointmentsProvider);
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Your visit was moved')));
                },
              ),
            if (invoice != null)
              DsListRow(icon: Icons.file_download_outlined, title: 'Download invoice', subtitle: formatAppointmentInvoiceHumanRef(invoice), onTap: () => context.push('/appointment/$appointmentId/invoice')),
            if (hasReview)
              const DsListRow(icon: Icons.star_rounded, tone: DsTone.green, title: 'Review sent', subtitle: 'Thank you for rating this visit')
            else if (canReview && doctorId.isNotEmpty)
              DsListRow(icon: Icons.star_outline_rounded, title: 'Write a review', subtitle: 'Rate your visit', onTap: () => _writeReview(context, ref, doctorId: doctorId, patientId: patientId)),
            if (!stopped) ...[
              const DsLabel('Your visit, step by step'),
              DsSteps(
                [
                  ('Booked', paymentStatus == 'PAID' ? 'Platform fee paid' : 'Your request is saved'),
                  ('Confirmed', video ? 'Your call time is fixed' : 'The hospital has your slot'),
                  if (type.toUpperCase() == 'OPD') ('Check in', 'Opens on the day of the visit'),
                  (video ? 'Video call' : 'Consultation', payAtHospital != null && payAtHospital > 0 && !video ? 'Pay ₹${NumberFormat('#,##0').format(payAtHospital)} at the hospital' : 'Meet your doctor'),
                ],
                current: done ? 4 : (s.contains('confirm') || s.contains('reschedul') ? 2 : 1),
              ),
            ],
            const DsLabel('Prescriptions'),
            if (rxAsync.isLoading)
              const LinearProgressIndicator()
            else if (rx.isEmpty)
              const DsFootnote('No prescription yet.')
            else
              DsGroup(children: [
                for (final (i, item) in rx.indexed)
                  DsRow(
                    icon: Icons.medication_outlined,
                    title: 'Prescription ${i + 1}',
                    subtitle: 'Download PDF',
                    onTap: () {
                      final pdf = item['pdf_file']?.toString();
                      openDocument(context, ref.read(apiClientProvider), pdf != null && pdf.isNotEmpty ? resolveMediaUrl(pdf) : '${normalizeApiBaseUrl(kApiBaseUrl)}prescription/generatePDF/${item['id']}');
                    },
                  ),
              ]),
            if (files.isNotEmpty) ...[
              const DsLabel('Patient files'),
              DsGroup(children: [
                for (final file in files)
                  DsRow(
                    icon: Icons.description_outlined,
                    tone: DsTone.green,
                    title: file['file_name']?.toString() ?? 'File',
                    onTap: () {
                      final url = resolveMediaUrl(file['file']?.toString());
                      if (url.isNotEmpty) _openUrl(url);
                    },
                  ),
              ]),
            ],
            if (phone.isNotEmpty || whatsapp.isNotEmpty || email.isNotEmpty || ambulance.isNotEmpty) ...[
              const DsLabel('Contact the hospital'),
              DsGroup(children: [
                if (phone.isNotEmpty) DsRow(icon: Icons.call_outlined, title: 'Call', subtitle: phone, onTap: () => _openUrl('tel:$phone')),
                if (whatsapp.isNotEmpty) DsRow(icon: Icons.chat_outlined, tone: DsTone.green, title: 'WhatsApp', onTap: () => _openUrl('https://wa.me/${whatsapp.replaceAll(RegExp(r'[^0-9+]'), '')}')),
                if (email.isNotEmpty) DsRow(icon: Icons.mail_outline_rounded, title: 'Email', subtitle: email, onTap: () => _openUrl('mailto:$email')),
                if (ambulance.isNotEmpty) DsRow(icon: Icons.airport_shuttle_outlined, tone: DsTone.danger, title: 'Ambulance', subtitle: ambulance, onTap: () => _openUrl('tel:$ambulance')),
              ]),
            ],
            if (cancelReqStatus != null) ...[
              const DsLabel('Cancellation request'),
              DsGroup(children: [
                DsRow(title: 'Current status', trailing: DsTag(cancelReqStatus, tone: DsTone.warn)),
                for (final item in cancelHistoryAsync.valueOrNull ?? const <Map<String, dynamic>>[])
                  DsRow(
                    title: item['status']?.toString() ?? '',
                    value: () {
                      final at = DateTime.tryParse(item['created_at']?.toString() ?? '');
                      return at == null ? '' : DateFormat('d MMM, h:mm a').format(at.toLocal());
                    }(),
                  ),
              ]),
            ],
          ],
        );
      },
    );
  }
}

/// On-screen invoice for a consultation, with the PDF one tap away.
final class AppointmentInvoiceScreen extends ConsumerWidget {
  const AppointmentInvoiceScreen({super.key, required this.appointmentId});
  final String appointmentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final invoiceAsync = ref.watch(appointmentInvoiceProvider(appointmentId));
    final appt = ref.watch(appointmentDetailProvider(appointmentId)).valueOrNull ?? const <String, dynamic>{};
    return invoiceAsync.when(
      loading: () => const DsScreen(title: 'Invoice', body: LoadingView()),
      error: (e, _) => DsScreen(title: 'Invoice', body: ErrorStateView(message: e.toString(), onRetry: () => ref.invalidate(appointmentInvoiceProvider(appointmentId)))),
      data: (invoice) {
        if (invoice == null) return const DsScreen(title: 'Invoice', body: EmptyStateView(title: 'No invoice yet', icon: Icons.receipt_long_outlined));
        String v(List<String> keys) {
          for (final k in keys) {
            final value = invoice[k]?.toString().trim() ?? '';
            if (value.isNotEmpty && value != 'null') return value;
          }
          return '';
        }
        String money(List<String> keys) {
          final n = num.tryParse(v(keys));
          return n == null ? '' : '₹${NumberFormat('#,##0.##').format(n)}';
        }
        final number = formatAppointmentInvoiceHumanRef(invoice);
        final url = '${normalizeApiBaseUrl(kApiBaseUrl)}invoice/generatePDF/${invoice['id']}';
        final created = DateTime.tryParse(v(['invoice_date', 'created_at']));
        final patient = [appt['patient_f_name'], appt['patient_l_name']].where((e) => e != null && '$e'.trim().isNotEmpty).join(' ');
        final total = money(['total_amount', 'amount']);
        final tax = money(['tax', 'total_tax_amount']);
        final what = v(['description', 'invoice_description']);
        final paid = v(['status', 'payment_status']).toLowerCase() == 'paid';
        final usual = num.tryParse('${appt['original_fee'] ?? ''}');
        final atHospital = num.tryParse('${appt['estimated_hospital_amount'] ?? ''}');
        final visited = ['visited', 'completed'].contains('${appt['status']}'.toLowerCase());
        String rupees(num n) => '₹${NumberFormat('#,##0.##').format(n)}';
        final payment = <(String, String)>[
          if (v(['payment_method']).isNotEmpty) ('Method', v(['payment_method'])),
          if (v(['payment_transaction_id', 'transaction_id']).isNotEmpty) ('Reference', v(['payment_transaction_id', 'transaction_id'])),
          if (v(['status', 'payment_status']).isNotEmpty) ('Status', v(['status', 'payment_status'])),
        ];
        return DsScreen(
          title: 'Invoice',
          children: [
            DsSummary([
              ('Invoice', number),
              if (created != null) ('Date', DateFormat('d MMM yyyy').format(created.toLocal())),
              if (appt.isNotEmpty) ('Doctor', visitDoctor(appt)),
              if (patient.isNotEmpty) ('Patient', patient),
            ]),
            const SizedBox(height: 12),
            DsSummary([
              if (what.isNotEmpty) (what, total),
              if (tax.isNotEmpty) ('Tax', tax),
            ], totalLabel: paid ? 'Paid online' : 'Total', total: total.isEmpty ? '—' : total),
            const SizedBox(height: 12),
            DsGroup(children: [
              DsRow(icon: Icons.download_rounded, title: 'Download PDF', onTap: () => openDocument(context, ref.read(apiClientProvider), url)),
              DsRow(icon: Icons.ios_share_rounded, tone: DsTone.green, title: 'Share', onTap: () => sharePdf(context, ref.read(apiClientProvider), url, fileName: 'MediSlash-invoice-$number', text: 'MediSlash invoice $number')),
            ]),
            if (payment.isNotEmpty) ...[const DsLabel('Payment'), DsSummary(payment)],
            if (usual != null && usual > 0 && atHospital != null && atHospital > 0) ...[
              DsLabel(visited ? 'Paid at the hospital' : 'To pay at the hospital'),
              DsSummary([
                ('Consultation fee', rupees(usual)),
                if (usual > atHospital) ('MediSlash discount', '- ${rupees(usual - atHospital)}'),
              ], totalLabel: 'At the hospital', total: rupees(atHospital)),
            ],
          ],
        );
      },
    );
  }
}
