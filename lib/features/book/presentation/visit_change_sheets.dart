import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/book/data/appointment_booking_logic.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/shared/widgets/time_slot_picker.dart';

typedef RescheduleSubmit = Future<void> Function({required String appointmentId, required String date, required String time});

/// Moves a visit. The server checks that the visit belongs to the caller and that the time is free.
final rescheduleSubmitProvider = Provider<RescheduleSubmit>((ref) {
  return ({required appointmentId, required date, required time}) async {
    final res = await ref.read(apiClientProvider).post(
          ApiEndpoints.appointmentRescheduled,
          auth: true,
          data: {'id': appointmentId, 'date': date, 'time_slots': time},
        );
    if (!res.isSuccessful) throw ApiException(res.message ?? 'Could not move the visit');
  };
});

/// Appointment type code from the stored label.
String visitTypeCode(String type) {
  final t = type.toLowerCase();
  if (t.contains('video') || t.contains('zoom')) return '2';
  if (t.contains('emergency')) return '3';
  if (t.contains('home')) return '4';
  return '1';
}

/// Only booked, not yet finished visits with a listed doctor can be moved.
bool canReschedule(Map<String, dynamic> appt) {
  final status = appt['status']?.toString().toLowerCase() ?? '';
  final doctor = appt['doct_id']?.toString() ?? '';
  return const ['pending', 'confirmed', 'rescheduled'].contains(status) && doctor.isNotEmpty && doctor != '0' && doctor != 'null';
}

Widget _sheetBar(BuildContext context, String title, String back) => Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 2),
      child: Row(children: [
        SizedBox(width: 88, child: Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: () => Navigator.pop(context), child: Text(back)))),
        Expanded(child: Text(title, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textPrimary, fontSize: 17, fontWeight: FontWeight.w700))),
        const SizedBox(width: 88),
      ]),
    );

Future<T?> _sheet<T>(BuildContext context, Widget child, {double height = 0.92}) => showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      backgroundColor: AppColors.listBackground,
      builder: (_) => FractionallySizedBox(heightFactor: height, child: child),
    );

/// Returns true when the visit was moved.
Future<bool> showRescheduleSheet(BuildContext context, Map<String, dynamic> appt) async => await _sheet<bool>(context, RescheduleSheet(appt)) ?? false;

final class RescheduleSheet extends ConsumerStatefulWidget {
  const RescheduleSheet(this.appt, {super.key});

  final Map<String, dynamic> appt;

  @override
  ConsumerState<RescheduleSheet> createState() => _RescheduleSheetState();
}

final class _RescheduleSheetState extends ConsumerState<RescheduleSheet> {
  late final List<DateTime> _dates = [
    for (var i = 0; i < 15; i++) DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day + i),
  ];
  late DateTime _date = _dates.first;
  AppointmentSlot? _slot;
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    final slot = _slot;
    if (slot == null || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(rescheduleSubmitProvider)(
        appointmentId: '${widget.appt['id']}',
        date: DateFormat('yyyy-MM-dd').format(_date),
        time: slot.timeStart,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _slot = null;
          _error = e.toString();
        });
        ref.invalidate(appointmentSlotsProvider);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final type = widget.appt['type']?.toString() ?? 'OPD';
    final request = (
      doctorUserId: '${widget.appt['doct_id']}',
      clinicId: widget.appt['clinic_id']?.toString(),
      appointmentType: visitTypeCode(type),
      date: _date,
      typeApiLabel: type,
    );
    final slots = ref.watch(appointmentSlotsProvider(request));

    return Column(children: [
      _sheetBar(context, 'Reschedule', 'Cancel'),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, 20),
          children: [
            const DsLabel('Pick a new date', top: 6),
            DsDateStrip(
              dates: _dates,
              selected: _date,
              onSelected: _saving
                  ? null
                  : (d) => setState(() {
                        _date = d;
                        _slot = null;
                        _error = null;
                      }),
            ),
            if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: TextStyle(color: AppColors.error, fontSize: 13))),
            ...slots.when(
              loading: () => [const SizedBox(height: 160, child: LoadingView(message: 'Loading times…'))],
              error: (e, _) => [ErrorStateView(message: e.toString(), onRetry: () => ref.invalidate(appointmentSlotsProvider(request)))],
              data: (all) => all.isEmpty
                  ? [const DsFootnote('No times on this day. Try another date.')]
                  : [
                      for (final part in groupSlotsByPartOfDay(all)) ...[
                        DsLabel(part.$1),
                        TimeSlotPicker(
                          slots: [for (final s in part.$2) s.displayLabel],
                          selected: _slot?.displayLabel,
                          isUnavailable: (label) => part.$2.any((s) => s.displayLabel == label && !s.available),
                          onSelected: (label) => setState(() => _slot = part.$2.firstWhere((s) => s.displayLabel == label)),
                        ),
                      ],
                    ],
            ),
          ],
        ),
      ),
      DsBottomArea(child: DsButton('Confirm new time', loading: _saving, onPressed: _slot == null ? null : _save)),
    ]);
  }
}

const kCancelReasons = ['My plans changed', 'I booked the wrong time', 'Doctor not needed now', 'Another reason'];

/// Returns the chosen reason, or null when the visit is kept.
Future<String?> showCancelReasonSheet(BuildContext context) => _sheet<String>(context, const CancelReasonSheet(), height: 0.72);

final class CancelReasonSheet extends StatefulWidget {
  const CancelReasonSheet({super.key});

  @override
  State<CancelReasonSheet> createState() => _CancelReasonSheetState();
}

final class _CancelReasonSheetState extends State<CancelReasonSheet> {
  String? _reason;

  @override
  Widget build(BuildContext context) => Column(children: [
        _sheetBar(context, 'Cancel visit', 'Keep it'),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, 20), children: [
            const DsLabel('Why are you cancelling?', top: 6),
            DsGroup(children: [
              for (final r in kCancelReasons) DsRow(title: r, selected: _reason == r, onTap: () => setState(() => _reason = r)),
            ]),
            const DsFootnote('Refunds follow the payment policy.'),
          ]),
        ),
        DsBottomArea(child: DsButton('Request cancellation', arrow: false, kind: DsButtonKind.danger, onPressed: _reason == null ? null : () => Navigator.pop(context, _reason))),
      ]);
}
