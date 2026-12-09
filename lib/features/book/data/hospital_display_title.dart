import 'package:medislashapk/shared/widgets/app_widgets.dart';

/// Patient-facing hospital label: "Organisation - branch" when both exist.
/// Mirrors website `formatHospitalBranchTitle.js` / API `display_title`.

String _extractOrgName(Map<String, dynamic> entity) {
  final nested = entity['organisation'] ?? entity['org'];
  final nestedName = nested is Map ? nested['name']?.toString().trim() : null;
  for (final value in [
    entity['organisation_name']?.toString(),
    entity['clinic_organisation_name']?.toString(),
    nestedName,
  ]) {
    final t = value?.trim() ?? '';
    if (t.isNotEmpty) return t;
  }
  return '';
}

String _extractBranchName(Map<String, dynamic> entity) {
  for (final key in ['title', 'clinic_title']) {
    final t = entity[key]?.toString().trim() ?? '';
    if (t.isNotEmpty) return t;
  }
  return '';
}

String _formatOrgBranch(String org, String branch) {
  if (org.isEmpty) return branch.isEmpty ? 'Hospital' : branch;
  if (branch.isEmpty) return org;
  final orgLower = org.toLowerCase();
  final branchLower = branch.toLowerCase();
  if (branchLower == orgLower) return org;
  // Org name already contains the short branch label — keep org.
  if (orgLower.contains(branchLower) && branch.length < org.length) return org;
  // Branch is more specific (e.g. "Ankura Hospital Kukatpally") — keep a
  // location-distinct label so multi-branch orgs don't all look identical.
  if (branchLower.contains(orgLower)) {
    if (branchLower.startsWith(orgLower)) {
      final rest = branch.substring(org.length).replaceFirst(RegExp(r'^[\s\-–,|/]+'), '').trim();
      if (rest.isNotEmpty) return '$org - $rest';
    }
    return branch;
  }
  return '$org - $branch';
}

/// Prefer API `display_title`, else "Organisation - location".
String hospitalBranchDisplayTitle(Map<String, dynamic> entity) {
  final preset = entity['display_title']?.toString().trim() ?? '';
  if (preset.isNotEmpty) return preset;
  return _formatOrgBranch(_extractOrgName(entity), _extractBranchName(entity));
}

String? hospitalAreaLine(Map<String, dynamic> entity) {
  for (final key in ['area', 'locality', 'landmark', 'city_name', 'city']) {
    final v = entity[key];
    if (v == null) continue;
    if (v is Map) {
      final name = v['name']?.toString().trim() ?? '';
      if (name.isNotEmpty) return name;
    } else {
      final t = v.toString().trim();
      if (t.isNotEmpty && t != 'null') return t;
    }
  }
  return null;
}

String? hospitalPhoneLine(Map<String, dynamic> entity) {
  for (final key in ['phone', 'contact', 'mobile', 'helpline']) {
    final t = entity[key]?.toString().trim() ?? '';
    if (t.isNotEmpty && t != 'null') return t;
  }
  return null;
}

String? hospitalAddressLine(Map<String, dynamic> entity) {
  final t = entity['address']?.toString().trim() ?? '';
  if (t.isEmpty || t == 'null') return null;
  return t;
}

double hospitalDiscountPercent(Map<String, dynamic>? entity, String key) {
  if (entity == null) return 0;
  return double.tryParse(entity[key]?.toString() ?? '') ?? 0;
}

/// Website `HospitalSavingsPanel` tiers — only categories with discount > 0.
List<({String id, String label, double pct})> hospitalSavingsTiers(Map<String, dynamic>? item) {
  if (item == null) return const [];
  final consult = [
    hospitalDiscountPercent(item, 'opd_discount_percent'),
    hospitalDiscountPercent(item, 'consultancy_discount_percent'),
  ].reduce((a, b) => a > b ? a : b);
  final raw = <({String id, String label, double pct})>[
    (id: 'consultation', label: 'OPD', pct: consult),
    (id: 'diagnostics', label: 'Labs', pct: hospitalDiscountPercent(item, 'diagnostics_discount_percent')),
    (id: 'ipd', label: 'IPD', pct: hospitalDiscountPercent(item, 'ipd_discount_percent')),
  ];
  return [for (final t in raw) if (t.pct > 0) t];
}

bool _isPromotedClinic(Map<String, dynamic> c) {
  final v = c['is_promoted'];
  return v == true || v == 1 || v == '1';
}

/// Website `pickClinicHeroCentre` — promoted, then main branch, then first.
Map<String, dynamic> pickClinicHeroCentre(List<Map<String, dynamic>> centres) {
  if (centres.isEmpty) return const {};
  for (final c in centres) {
    if (_isPromotedClinic(c)) return c;
  }
  for (final c in centres) {
    if (c['parent_clinic_id'] == null) return c;
  }
  return centres.first;
}

/// Prefer main branch (`parent_clinic_id` null) for org-wide savings — website parity.
Map<String, dynamic> pickClinicSavingsCentre(List<Map<String, dynamic>> centres) {
  if (centres.isEmpty) return const {};
  for (final c in centres) {
    if (c['parent_clinic_id'] == null) return c;
  }
  for (final c in centres) {
    if (_isPromotedClinic(c)) return c;
  }
  return centres.first;
}

/// Flat `organisation_logo_path` (API) or nested `organisation.logo_path`.
String organisationLogoUrl(Map<String, dynamic> entity) {
  final flat = resolveMediaUrl(entity['organisation_logo_path']?.toString());
  if (flat.isNotEmpty) return flat;
  final nested = entity['organisation'] ?? entity['org'];
  if (nested is Map) {
    final fromNested = resolveMediaUrl(
      (nested['logo_path'] ?? nested['logo'] ?? nested['image'])?.toString(),
    );
    if (fromNested.isNotEmpty) return fromNested;
  }
  return '';
}

/// Website Clinics.jsx card image:
/// - multi-branch network → org logo, else hero branch image
/// - standalone / single branch → hero branch image
String hospitalListingImageUrl({
  required Map<String, dynamic> hero,
  required bool isNetworkMulti,
  List<Map<String, dynamic>> centres = const [],
}) {
  if (isNetworkMulti) {
    // A real photo of one of the branches fills the card; the brand logo is only the fallback.
    final photo = entityImageUrl(hero);
    if (photo.isNotEmpty) return photo;
    for (final c in centres) {
      final u = entityImageUrl(c);
      if (u.isNotEmpty) return u;
    }
    final fromHero = organisationLogoUrl(hero);
    if (fromHero.isNotEmpty) return fromHero;
    for (final c in centres) {
      final u = organisationLogoUrl(c);
      if (u.isNotEmpty) return u;
    }
  }
  return entityImageUrl(hero);
}
