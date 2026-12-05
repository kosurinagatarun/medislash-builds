/// Display refs for doctor / lab appointments (website `displayReference.js` subset).
String formatAppointmentRef(Map<String, dynamic> row) {
  final display = row['booking_reference_display']?.toString().trim() ?? '';
  if (display.isNotEmpty) return display;
  final raw = row['booking_reference']?.toString().trim() ?? '';
  if (raw.isNotEmpty) return raw;
  final id = row['id'] ?? row['appointment_id'];
  final dateRaw = (row['date'] ?? row['created_at'] ?? row['appointment_date'])?.toString() ?? '';
  final ymd = dateRaw.length >= 10 ? dateRaw.substring(0, 10) : '';
  if (id != null && ymd.length == 10) {
    final parts = ymd.split('-');
    if (parts.length == 3) {
      return 'MDSH${parts[0]}${parts[1]}${parts[2]}A$id';
    }
  }
  if (id != null) return '#$id';
  return '—';
}

String formatAppointmentInvoiceHumanRef(Map<String, dynamic> invoice) {
  final display = invoice['invoice_number']?.toString().trim() ??
      invoice['invoice_id']?.toString().trim() ??
      invoice['human_ref']?.toString().trim() ??
      '';
  if (display.isNotEmpty) return display;
  final id = invoice['id'];
  return id != null ? 'INVMDSH$id' : 'Invoice';
}

String formatDiagnosticBookingRef(Map<String, dynamic> row) {
  final raw = row['booking_reference']?.toString().trim() ??
      row['order_number']?.toString().trim() ??
      '';
  if (raw.isNotEmpty) return raw;
  final id = row['id'];
  return id != null ? '#$id' : '—';
}
