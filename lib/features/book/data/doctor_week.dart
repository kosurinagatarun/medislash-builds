import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/features/book/data/appointment_booking_logic.dart';

const kWeekDays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

/// Published OPD hours per weekday, e.g. `{'Monday': '10:00 AM - 5:30 PM'}`.
/// Days without published times are absent.
final doctorWeekProvider = FutureProvider.family<Map<String, String>, ({String doctorUserId, String clinicId})>((ref, who) async {
  final client = ref.read(apiClientProvider);
  final days = await Future.wait([
    for (final day in kWeekDays)
      client.get(intervalEndpoint('1', who.doctorUserId, day), query: who.clinicId.isEmpty ? null : {'clinic_id': who.clinicId}, auth: true),
  ]);
  return {
    for (final (i, response) in days.indexed)
      if (parseIntervalRows(response.data) case final slots when slots.isNotEmpty) kWeekDays[i]: hoursRange(slots),
  };
});

/// First start to last end (or last start when no end is published).
String hoursRange(List<AppointmentSlot> slots) {
  final starts = [for (final s in slots) s.timeStart]..sort();
  final ends = [for (final s in slots) s.timeEnd.isEmpty ? s.timeStart : s.timeEnd]..sort();
  return '${formatSlotLabel(starts.first)} - ${formatSlotLabel(ends.last)}';
}
