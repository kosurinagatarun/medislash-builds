/// Rules for the visit pass. Appointment dates and times are Indian Standard Time.
library;

const _ist = Duration(hours: 5, minutes: 30);

/// Visits publish only a start time; directions stay up for this long after it.
const kVisitLength = Duration(hours: 1);

/// Start of the visit in UTC, or null when the date or time cannot be read.
DateTime? visitStartUtc(Map<String, dynamic> appt) {
  final date = DateTime.tryParse(appt['date']?.toString() ?? '');
  final raw = (appt['time_slots'] ?? appt['time'])?.toString().trim() ?? '';
  final m = RegExp(r'^(\d{1,2}):(\d{2})(?::\d{2})?\s*([AaPp][Mm])?').firstMatch(raw);
  if (date == null || m == null) return null;
  var hour = int.parse(m[1]!);
  final minute = int.parse(m[2]!);
  final half = m[3]?.toLowerCase();
  if (half != null) hour = hour % 12 + (half == 'pm' ? 12 : 0);
  if (hour > 23 || minute > 59) return null;
  return DateTime.utc(date.year, date.month, date.day, hour, minute).subtract(_ist);
}

/// Get directions shows from 30 minutes before the visit until it ends.
bool directionsOpen(Map<String, dynamic> appt, DateTime now) {
  final start = visitStartUtc(appt);
  if (start == null) return false;
  final t = now.toUtc();
  return !t.isBefore(start.subtract(const Duration(minutes: 30))) && t.isBefore(start.add(kVisitLength));
}
