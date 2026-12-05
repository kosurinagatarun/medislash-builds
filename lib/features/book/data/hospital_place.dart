import 'package:medislashapk/features/book/data/hospital_display_title.dart';

/// Short names for hospital branches, built only from the hospital's own record.

String _s(dynamic v) {
  final t = '${v ?? ''}'.trim();
  return t == 'null' ? '' : t;
}

const _generic = {'hospital', 'hospitals', 'clinic', 'centre', 'center'};

/// "Srikara Kompally" → "Kompally", "TX - Uppal" → "Uppal".
String branchShortName(Map<String, dynamic> h) {
  final org = _s(h['organisation_name']);
  var t = _s(h['title']);
  if (t.isEmpty) t = hospitalBranchDisplayTitle(h);
  if (org.isEmpty) return t;
  final dash = t.split(RegExp(r'\s+-\s+|,\s+'));
  if (dash.length > 1) return dash.last.length > 3 ? dash.last : dash.first;
  final orgWords = org.toLowerCase().split(RegExp(r'\s+'));
  final words = t.split(RegExp(r'\s+'));
  var i = 0;
  while (i < words.length - 1 && i < orgWords.length && words[i].toLowerCase() == orgWords[i]) {
    i++;
  }
  final rest = words.sublist(i).join(' ');
  return _generic.contains(rest.toLowerCase()) ? t : rest;
}

/// Area from the end of a postal address: the part before city, state and pincode.
String _areaFromAddress(String address, String city) {
  final parts = [
    for (final p in address.split(',').map((e) => e.trim()))
      if (p.isNotEmpty &&
          !RegExp(r'telangana|andhra|india|district|pradesh|maharashtra|odisha|roster|\d{5}', caseSensitive: false).hasMatch(p) &&
          p.toLowerCase() != city.toLowerCase() &&
          p.toLowerCase() != 'hyderabad' &&
          p.toLowerCase() != 'secunderabad')
        p,
  ];
  if (parts.isEmpty) return '';
  final last = parts.last.replaceAll(RegExp(r'[.\-–]+$'), '').trim();
  return last.length > 32 ? '' : last;
}

bool _branchIsPlace(Map<String, dynamic> h, String branch) =>
    branch.isNotEmpty && ('${_s(h['address'])} ${_s(h['locality_name'])}'.toLowerCase().contains(branch.toLowerCase()) || branch == _s(h['city_title']));

/// Area line under a hospital name.
String hospitalPlace(Map<String, dynamic> h) {
  final locality = _s(h['locality_name']).isNotEmpty ? _s(h['locality_name']) : (h['locality'] is Map ? _s((h['locality'] as Map)['name']) : '');
  if (locality.isNotEmpty) return locality;
  final branch = branchShortName(h);
  if (_s(h['organisation_name']).isNotEmpty && _branchIsPlace(h, branch)) return branch;
  final fromAddress = _areaFromAddress(_s(h['address']), _s(h['city_title']));
  return fromAddress.isNotEmpty ? fromAddress : _s(h['city_title']);
}

/// Brand name when the area line already identifies the branch, else the full name.
String hospitalCardTitle(Map<String, dynamic> h) {
  final org = _s(h['organisation_name']);
  final full = hospitalBranchDisplayTitle(h);
  if (org.isNotEmpty) {
    final branch = branchShortName(h);
    if (branch.toLowerCase() == org.toLowerCase() || _branchIsPlace(h, branch)) return org;
    return full;
  }
  final split = full.lastIndexOf(' - ');
  if (split > 0 && _branchIsPlace(h, full.substring(split + 3))) return full.substring(0, split);
  return full;
}

/// True only when the record says the hospital is NABH accredited.
bool hospitalNabh(Map<String, dynamic> h) {
  final v = _s(h['nabh_status']).toLowerCase();
  return v.isNotEmpty && !RegExp(r'^(0|false|no|none|not)').hasMatch(v);
}

/// Savings of one hospital by kind: OPD, lab tests, admission. Zero when absent.
({double opd, double labs, double admission}) hospitalSavings(Map<String, dynamic> h) {
  var opd = 0.0, labs = 0.0, admission = 0.0;
  for (final t in hospitalSavingsTiers(h)) {
    if (t.id == 'consultation') opd = t.pct;
    if (t.id == 'diagnostics') labs = t.pct;
    if (t.id == 'ipd') admission = t.pct;
  }
  return (opd: opd, labs: labs, admission: admission);
}
