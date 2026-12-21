import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/location/selected_city_provider.dart';

final class AppointmentSlot {
  const AppointmentSlot({
    required this.timeStart,
    required this.timeEnd,
    this.available = true,
  });

  final String timeStart;
  final String timeEnd;
  final bool available;

  String get displayLabel => formatSlotLabel(timeStart);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppointmentSlot && timeStart == other.timeStart && timeEnd == other.timeEnd;

  @override
  int get hashCode => Object.hash(timeStart, timeEnd);
}

final class AppointmentTypeOption {
  const AppointmentTypeOption({required this.code, required this.label});

  final String code;
  final String label;
}

const kVideoManual = 'Video Consultant';
const kVideoZoom = 'Zoom Video Call';

const _appointmentTypeOptions = [
  AppointmentTypeOption(code: '1', label: 'OPD'),
  AppointmentTypeOption(code: '2', label: 'Video Call'),
  AppointmentTypeOption(code: '3', label: 'Emergency'),
  AppointmentTypeOption(code: '4', label: 'Home Visit'),
];

bool isZoomVideoMode(String? mode) => (mode ?? 'manual').toLowerCase() == 'zoom';

String videoTypeForDoctor(Map<String, dynamic> doctor) =>
    isZoomVideoMode(doctor['video_call_mode']?.toString()) ? kVideoZoom : kVideoManual;

bool isVideoType(String? type) => type == kVideoManual || type == kVideoZoom;

bool isZoomType(String? type) => type == kVideoZoom;

bool isAppointmentJoinHidden(String? status) {
  final s = (status ?? '').toLowerCase();
  return s.contains('cancel') || s.contains('reject');
}

String appointmentTypeLabel(String typeCode, {Map<String, dynamic>? doctor}) {
  return switch (typeCode) {
    '2' => doctor != null ? videoTypeForDoctor(doctor) : kVideoManual,
    '3' => 'Emergency',
    '4' => 'Home Visit',
    _ => 'OPD',
  };
}

String dayNameForDate(DateTime date) => DateFormat('EEEE').format(date);

String formatSlotLabel(String timeStart) {
  final parts = timeStart.split(':');
  if (parts.length < 2) return timeStart;
  final hour = int.tryParse(parts[0]) ?? 0;
  final minute = int.tryParse(parts[1]) ?? 0;
  final dt = DateTime(2000, 1, 1, hour, minute);
  return DateFormat('h:mm a').format(dt);
}

bool isDoctorTypeEnabled(Map<String, dynamic> doctor, String typeCode) {
  return switch (typeCode) {
    '2' => _flag(doctor['video_appointment']),
    '3' => _flag(doctor['emergency_appointment']) || _flag(doctor['emergency']),
    '4' => _flag(doctor['home_visit_appointment']),
    _ => _flag(doctor['clinic_appointment']),
  };
}

bool _flag(dynamic value) => value == 1 || value == '1' || value == true;

List<AppointmentTypeOption> availableAppointmentTypes(Map<String, dynamic> doctor) {
  final enabled = [
    for (final option in _appointmentTypeOptions)
      if (isDoctorTypeEnabled(doctor, option.code))
        option.code == '2'
            ? AppointmentTypeOption(code: option.code, label: videoTypeForDoctor(doctor))
            : option,
  ];
  return enabled.isEmpty ? const [AppointmentTypeOption(code: '1', label: 'In-clinic (OPD)')] : enabled;
}

bool isOnCallBooking(Map<String, dynamic> doctor) => _flag(doctor['on_call_booking']);

double _feeNum(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}

double appointmentServiceFee(Map<String, dynamic> doctor, String typeCode) {
  return switch (typeCode) {
    '2' => _feeNum(doctor['video_fee']),
    '3' => _feeNum(doctor['emg_fee']) > 0 ? _feeNum(doctor['emg_fee']) : _feeNum(doctor['opd_fee']),
    '4' => _feeNum(doctor['home_visit_fee']),
    _ => _feeNum(doctor['opd_fee']),
  };
}

double appointmentDiscountPercent(Map<String, dynamic> doctor, String typeCode) {
  return switch (typeCode) {
    '2' => _feeNum(doctor['video_consultation_discount_percent']),
    '3' => _feeNum(doctor['emergency_discount_percent']),
    '4' => _feeNum(doctor['home_visit_discount_percent']),
    _ => _feeNum(doctor['opd_discount_percent']),
  };
}

double appointmentServiceDiscount(Map<String, dynamic> doctor, String typeCode, double fee) {
  return fee * appointmentDiscountPercent(doctor, typeCode) / 100;
}

String? callbackBookingType(Map<String, dynamic> doctor, String typeCode) {
  if (typeCode == '2' && _flag(doctor['video_callback_booking'])) return 'video';
  if (typeCode == '3' && _flag(doctor['emergency_callback_booking'])) return 'emergency';
  return null;
}

String intervalEndpoint(String typeCode, String doctorUserId, String dayName) {
  final base = switch (typeCode) {
    '2' => 'get_doctor_video_time_interval',
    '4' => 'get_doctor_home_visit_time_interval',
    _ => 'get_doctor_time_interval',
  };
  return '$base/$doctorUserId/$dayName';
}

List<AppointmentSlot> parseIntervalRows(dynamic data) {
  final rows = <Map<String, dynamic>>[];
  if (data is List) {
    for (final item in data) {
      if (item is Map) rows.add(Map<String, dynamic>.from(item));
    }
  } else if (data is Map) {
    final slots = data['slots'];
    if (slots is List) {
      for (final item in slots) {
        if (item is Map) rows.add(Map<String, dynamic>.from(item));
      }
    }
  }

  return [
    for (final row in rows)
      if (_slotTimeStart(row).isNotEmpty)
        AppointmentSlot(
          timeStart: _slotTimeStart(row),
          timeEnd: row['time_end']?.toString() ?? '',
        ),
  ];
}

String _slotTimeStart(Map<String, dynamic> row) {
  return row['time_start']?.toString() ?? row['time']?.toString() ?? '';
}

List<AppointmentSlot> filterPastSlotsForToday(List<AppointmentSlot> slots, DateTime date) {
  final today = DateTime.now();
  final isToday = date.year == today.year && date.month == today.month && date.day == today.day;
  if (!isToday) return slots;

  final now = DateTime.now();
  return [
    for (final slot in slots)
      if (_slotDateTime(date, slot.timeStart).isAfter(now)) slot,
  ];
}

DateTime _slotDateTime(DateTime date, String timeStart) {
  final parts = timeStart.split(':');
  final hour = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
  final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
  return DateTime(date.year, date.month, date.day, hour, minute);
}

Set<String> bookedSlotTimes(List<Map<String, dynamic>> booked, String dateIso) {
  final taken = <String>{};
  for (final row in booked) {
    if (row['date']?.toString() == dateIso) {
      final time = row['time_slots']?.toString();
      if (time != null && time.isNotEmpty) taken.add(time);
    }
  }
  return taken;
}

List<AppointmentSlot> mergeSlotAvailability({
  required List<AppointmentSlot> intervals,
  required Set<String> bookedTimes,
}) {
  return [
    for (final slot in intervals)
      AppointmentSlot(
        timeStart: slot.timeStart,
        timeEnd: slot.timeEnd,
        available: !bookedTimes.contains(slot.timeStart),
      ),
  ];
}

Future<List<AppointmentSlot>> fetchAppointmentSlots({
  required Ref ref,
  required String doctorUserId,
  required String? clinicId,
  required String appointmentType,
  required DateTime date,
  String? typeApiLabel,
}) async {
  final client = ref.read(apiClientProvider);
  final dayName = dayNameForDate(date);
  final dateIso = DateFormat('yyyy-MM-dd').format(date);
  final endpoint = intervalEndpoint(appointmentType, doctorUserId, dayName);
  final bookedType = typeApiLabel ?? appointmentTypeLabel(appointmentType);

  final intervalRes = await client.get(
    endpoint,
    query: clinicId != null && clinicId.isNotEmpty ? {'clinic_id': clinicId} : null,
    auth: true,
  );

  var slots = parseIntervalRows(intervalRes.data);
  slots = filterPastSlotsForToday(slots, date);

  final bookedRes = await client.get(
    ApiEndpoints.getBookedTimeSlots,
    query: {
      'doct_id': doctorUserId,
      'date': dateIso,
      'type': bookedType,
      if (clinicId != null && clinicId.isNotEmpty) 'clinic_id': clinicId,
    },
    auth: true,
  );

  final booked = bookedRes.listData;
  final taken = bookedSlotTimes(booked, dateIso);
  return mergeSlotAvailability(intervals: slots, bookedTimes: taken);
}

typedef AppointmentSlotsRequest = ({
  String doctorUserId,
  String? clinicId,
  String appointmentType,
  DateTime date,
  String typeApiLabel,
});

String appointmentSlotsCacheKey(AppointmentSlotsRequest request) {
  final dateIso = DateFormat('yyyy-MM-dd').format(request.date);
  return '${request.doctorUserId}|${request.clinicId ?? ''}|${request.appointmentType}|${request.typeApiLabel}|$dateIso';
}

final appointmentSlotsProvider = FutureProvider.autoDispose.family<List<AppointmentSlot>, AppointmentSlotsRequest>((ref, request) {
  return fetchAppointmentSlots(
    ref: ref,
    doctorUserId: request.doctorUserId,
    clinicId: request.clinicId,
    appointmentType: request.appointmentType,
    date: request.date,
    typeApiLabel: request.typeApiLabel,
  );
});

String? resolvedDoctorUserId(Map<String, dynamic> doctor, {String? fallback}) {
  final userId = doctorUserId(doctor, fallback: fallback);
  return userId.isEmpty ? null : userId;
}

/// Slots split into Morning (before noon), Afternoon (until 4 pm) and Evening.
List<(String, List<AppointmentSlot>)> groupSlotsByPartOfDay(List<AppointmentSlot> slots) {
  final parts = <String, List<AppointmentSlot>>{'Morning': [], 'Afternoon': [], 'Evening': []};
  for (final s in slots) {
    final hour = int.tryParse(s.timeStart.split(':').first.trim()) ?? 0;
    final pm = s.timeStart.toLowerCase().contains('pm');
    final h = pm && hour < 12 ? hour + 12 : hour;
    parts[h < 12 ? 'Morning' : (h < 16 ? 'Afternoon' : 'Evening')]!.add(s);
  }
  return [for (final e in parts.entries) if (e.value.isNotEmpty) (e.key, e.value)];
}
