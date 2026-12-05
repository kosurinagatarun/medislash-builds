import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/book/data/appointment_booking_logic.dart';
import 'package:medislashapk/features/book/data/hospital_fee.dart';
import 'package:medislashapk/features/book/presentation/booking_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';

const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// The next days that really have an open time for this doctor and visit type.
final class AvailableDays extends ConsumerWidget {
  const AvailableDays({super.key, required this.doctor, required this.doctorUserId, required this.type, required this.onPick});

  final Map<String, dynamic> doctor;
  final String doctorUserId;
  final String type;
  final ValueChanged<DateTime> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final open = <DateTime>[];
    var loading = false;
    for (var i = 0; i < 7; i++) {
      final date = DateTime(now.year, now.month, now.day + i);
      final slots = ref.watch(appointmentSlotsProvider((
        doctorUserId: doctorUserId,
        clinicId: doctor['clinic_id']?.toString(),
        appointmentType: type,
        date: date,
        typeApiLabel: appointmentTypeLabel(type, doctor: doctor),
      )));
      loading = loading || slots.isLoading;
      if (slots.valueOrNull?.any((s) => s.available) ?? false) open.add(date);
    }
    if (open.isEmpty && !loading) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Text('Available slots', style: TextStyle(color: AppColors.textPrimary, fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        if (open.isEmpty)
          const SizedBox(height: 52, child: Center(child: LinearProgressIndicator()))
        else
          Row(children: [
            for (var i = 0; i < 5; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: i >= open.length
                    ? const SizedBox.shrink()
                    : Semantics(
                        button: true,
                        child: Material(
                          color: i == 0 ? AppColors.action : AppColors.surfaceSubtle,
                          borderRadius: BorderRadius.circular(15),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(15),
                            onTap: () => onPick(open[i]),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '${_days[open[i].weekday - 1]}\n${_months[open[i].month - 1]} ${open[i].day}',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: i == 0 ? Colors.white : AppColors.textPrimary, fontSize: 11.5, height: 1.35, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
              ),
            ],
          ]),
      ],
    );
  }
}

/// Appointment type chooser. Returns the chosen code when "Consult now" is tapped.
Future<String?> showVisitTypeSheet(BuildContext context, {required Map<String, dynamic> doctor, required List<AppointmentTypeOption> options, required String selected}) {
  var choice = selected;
  const icons = {'1': Icons.local_hospital_outlined, '2': Icons.videocam_outlined, '3': Icons.emergency_outlined, '4': Icons.home_outlined};
  const names = {'1': 'OPD', '2': 'Video call', '3': 'Emergency', '4': 'Home visit'};
  const notes = {'1': 'Meet at the hospital', '2': 'Talk from home', '3': 'Priority visit', '4': 'The doctor comes to you'};
  return showModalBottomSheet<String>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.surface,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Appointment type', style: TextStyle(color: AppColors.textPrimary, fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            for (final o in options)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Builder(builder: (_) {
                  final fee = appointmentServiceFee(doctor, o.code);
                  final pay = (fee - appointmentServiceDiscount(doctor, o.code, fee)).clamp(0, double.infinity);
                  return RadioTile(
                    icon: icons[o.code] ?? Icons.event_outlined,
                    title: names[o.code] ?? o.label,
                    subtitle: notes[o.code],
                    selected: choice == o.code,
                    radio: false,
                    trailing: Text(isHospitalTariffFee(fee) ? 'At hospital' : '₹${pay.round()}', style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700)),
                    onTap: () => setSheet(() => choice = o.code),
                  );
                }),
              ),
            const SizedBox(height: 4),
            DsButton('Consult now', arrow: false, onPressed: () => Navigator.of(ctx).pop(choice)),
          ]),
        ),
      ),
    ),
  );
}
