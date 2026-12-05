import 'package:medislashapk/features/book/data/hospital_display_title.dart';

/// Doctor branch helpers mirroring website `NewAppoinmentsByDoctor.jsx`.

List<Map<String, dynamic>> doctorBranches(Map<String, dynamic>? doctor) {
  if (doctor == null) return const [];
  final raw = doctor['branches'];
  if (raw is! List) return const [];
  final parsed = <Map<String, dynamic>>[
    for (final item in raw)
      if (item is Map<String, dynamic>)
        item
      else if (item is Map)
        Map<String, dynamic>.from(item),
  ];
  if (parsed.isEmpty) return const [];

  // Prefer active branches when the API marks any inactive (website booking parity).
  final active = [
    for (final b in parsed)
      if (b['active'] == null || b['active'] == 1 || b['active'] == '1' || b['active'] == true) b,
  ];
  return active.isNotEmpty ? active : parsed;
}

Map<String, dynamic>? primaryDoctorBranch(List<Map<String, dynamic>> branches) {
  if (branches.isEmpty) return null;
  for (final b in branches) {
    final flag = b['is_primary'];
    if (flag == 1 || flag == '1' || flag == true) return b;
  }
  return branches.first;
}

Map<String, dynamic>? findDoctorBranch(
  List<Map<String, dynamic>> branches,
  String? clinicId,
) {
  if (clinicId == null || clinicId.isEmpty) return null;
  for (final b in branches) {
    if ('${b['clinic_id'] ?? ''}' == clinicId) return b;
  }
  return null;
}

/// Overlay branch clinic / fee / booking flags onto the doctor map.
Map<String, dynamic> mergeDoctorWithBranch(
  Map<String, dynamic> doc,
  Map<String, dynamic>? branch,
) {
  if (branch == null) return Map<String, dynamic>.from(doc);
  final out = Map<String, dynamic>.from(doc);
  void take(String key) {
    if (branch.containsKey(key) && branch[key] != null) {
      out[key] = branch[key];
    }
  }

  take('clinic_id');
  take('clinic_title');
  take('organisation_name');
  take('clinics_address');
  take('clinic_latitude');
  take('clinic_longitude');
  take('opd_fee');
  take('video_fee');
  take('emg_fee');
  take('home_visit_fee');
  take('clinic_appointment');
  take('video_appointment');
  take('video_call_mode');
  take('emergency_appointment');
  take('home_visit_appointment');
  take('on_call_booking');
  take('video_callback_booking');
  take('emergency_callback_booking');
  take('opd_discount_percent');
  take('video_consultation_discount_percent');
  take('emergency_discount_percent');
  take('home_visit_discount_percent');
  take('city_title');
  take('display_title');
  return out;
}

/// Short location label for branch tiles (location name · city — no full street address).
String doctorBranchSubtitle(Map<String, dynamic> branch) {
  final location = branch['clinic_title']?.toString().trim() ??
      hospitalAreaLine(branch) ??
      '';
  final city = branch['city_title']?.toString().trim() ?? '';
  if (location.isNotEmpty && city.isNotEmpty) {
    final locLower = location.toLowerCase();
    final cityLower = city.toLowerCase();
    if (locLower == cityLower || locLower.contains(cityLower)) return location;
    return '$location · $city';
  }
  if (location.isNotEmpty) return location;
  if (city.isNotEmpty) return city;
  return '';
}

/// True when this doctor practices at more than one hospital (detail `branches` array).
bool doctorHasMultipleHospitals(Map<String, dynamic>? doctor) =>
    doctorBranches(doctor).length > 1;

(String lat, String lng)? doctorBranchLatLng(Map<String, dynamic> branch) {
  final lat = branch['clinic_latitude'] ?? branch['latitude'] ?? branch['lat'];
  final lng = branch['clinic_longitude'] ?? branch['longitude'] ?? branch['lng'];
  if (lat == null || lng == null) return null;
  final latS = '$lat'.trim();
  final lngS = '$lng'.trim();
  if (latS.isEmpty || lngS.isEmpty || latS == 'null' || lngS == 'null') return null;
  return (latS, lngS);
}

String? doctorBranchMapsQuery(Map<String, dynamic> branch) {
  final coords = doctorBranchLatLng(branch);
  if (coords != null) return '${coords.$1},${coords.$2}';
  final address = branch['clinics_address']?.toString().trim() ??
      hospitalAddressLine(branch) ??
      '';
  if (address.isEmpty) return null;
  final title = hospitalBranchDisplayTitle(branch);
  final city = doctorBranchSubtitle(branch);
  return [title, address, city].where((e) => e.isNotEmpty).join(', ');
}

Uri? doctorBranchDirectionsUri(Map<String, dynamic> branch) {
  final query = doctorBranchMapsQuery(branch);
  if (query == null || query.isEmpty) return null;
  return Uri.parse(
    'https://www.google.com/maps/dir/?api=1&destination=${Uri.encodeComponent(query)}',
  );
}
