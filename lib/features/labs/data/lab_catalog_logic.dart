import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/utils/fuzzy_match.dart';

/// Lab listing helpers mirroring website DiagnosticCentres grouping/filters.

bool _flag(dynamic value) => value == 1 || value == '1' || value == true;

final class LabListingRow {
  const LabListingRow({
    required this.isNetwork,
    required this.title,
    required this.centres,
    this.organisation,
    this.hero,
  });

  final bool isNetwork;
  final String title;
  final List<Map<String, dynamic>> centres;
  final Map<String, dynamic>? organisation;
  final Map<String, dynamic>? hero;

  Map<String, dynamic> get primary => hero ?? centres.first;

  int get branchCount => centres.length;
}

String labCentreName(Map<String, dynamic> c) =>
    c['name']?.toString().trim().isNotEmpty == true
        ? c['name'].toString()
        : c['title']?.toString() ?? 'Lab';

const _genericLocalityNames = {
  'head office',
  'main office',
  'main',
  'hq',
  'corporate',
  'corporate office',
};

bool _isGenericLocalityName(String? name) {
  final n = (name ?? '').trim().toLowerCase();
  return n.isNotEmpty && _genericLocalityNames.contains(n);
}

String labOrganisationName(Map<String, dynamic> c) {
  final org = labOrganisation(c);
  final fromOrg = org?['name']?.toString().trim() ?? '';
  if (fromOrg.isNotEmpty) return fromOrg;
  final flat = c['organisation_name']?.toString().trim() ?? '';
  if (flat.isNotEmpty) return flat;
  return '';
}

/// Branch / area label for patient UI — locality preferred over branch name when useful.
String labLocationLabel(Map<String, dynamic> c, {String cityTitle = ''}) {
  final localityRaw = () {
    final loc = c['locality'];
    if (loc is Map) return loc['name']?.toString().trim() ?? '';
    return c['locality_name']?.toString().trim() ?? c['area']?.toString().trim() ?? '';
  }();
  final locality = _isGenericLocalityName(localityRaw) ? '' : localityRaw;
  final branch = labCentreName(c).trim();
  final city = cityTitle.trim();
  if (locality.isNotEmpty) return locality;
  if (branch.isNotEmpty && branch.toLowerCase() != 'lab') return branch;
  return city;
}

/// Website parity: `{Organisation} - {Location}` for diagnostic centres.
String diagnosticLabDisplayTitle(Map<String, dynamic> c, {String cityTitle = ''}) {
  final orgName = labOrganisationName(c);
  final branchName = labCentreName(c).trim();
  if (orgName.isEmpty) return branchName.isNotEmpty ? branchName : 'Lab';

  final location = labLocationLabel(c, cityTitle: cityTitle);
  if (location.isEmpty) return orgName;

  final orgLower = orgName.toLowerCase();
  final locLower = location.toLowerCase();
  if (locLower == orgLower || orgLower.contains(locLower) || locLower.contains(orgLower)) {
    return orgName;
  }
  return '$orgName - $location';
}

String? labOrgId(Map<String, dynamic> c) {
  final org = c['organisation'];
  if (org is Map) {
    final id = org['id'] ?? org['slug'];
    if (id != null) return id.toString();
  }
  final oid = c['organisation_id'] ?? c['organisation_slug'];
  return oid?.toString();
}

Map<String, dynamic>? labOrganisation(Map<String, dynamic> c) {
  final org = c['organisation'];
  if (org is Map<String, dynamic>) return org;
  if (org is Map) return Map<String, dynamic>.from(org);
  return null;
}

String labOrgSlug(Map<String, dynamic> c) {
  final org = labOrganisation(c);
  final slug = org?['slug']?.toString() ?? c['organisation_slug']?.toString();
  if (slug != null && slug.isNotEmpty) return slug;
  return labOrgId(c) ?? '';
}

bool labHomeCollection(Map<String, dynamic> c) => _flag(c['home_collection_available']);

bool labVisitBookingOnly(Map<String, dynamic> c) {
  if (c['booking_mode']?.toString() == 'appointment_only') return true;
  if (c['accepts_direct_test_orders_effective'] == false ||
      c['accepts_direct_test_orders_effective'] == 0 ||
      c['accepts_direct_test_orders_effective'] == '0') {
    return true;
  }
  return false;
}

String? labImageUrl(
  Map<String, dynamic> c, {
  Map<String, dynamic>? org,
  List<Map<String, dynamic>>? centres,
}) {
  String? resolvePath(String? raw) {
    final t = (raw ?? '').trim();
    if (t.isEmpty || t == 'null' || t == 'undefined') return null;
    // Many org logos are stored as diagnostics/orgs/{file} but the file is at diagnostics/{file}.
    final path = t.replaceFirst(RegExp(r'^diagnostics/orgs/', caseSensitive: false), 'diagnostics/');
    final url = resolveMediaUrl(path);
    return url.isEmpty ? null : url;
  }

  for (final key in ['image', 'profile_image']) {
    final hit = resolvePath(c[key]?.toString());
    if (hit != null) return hit;
  }
  if (centres != null) {
    for (final centre in centres) {
      for (final key in ['image', 'profile_image']) {
        final hit = resolvePath(centre[key]?.toString());
        if (hit != null) return hit;
      }
    }
  }

  final orgMap = org ?? labOrganisation(c);
  final fromOrg = orgMap?['logo_path']?.toString() ?? orgMap?['image']?.toString();
  return resolvePath(fromOrg);
}

List<({String label, bool highlight})> labDiscountBadges(Map<String, dynamic> c) {
  final badges = <({String label, bool highlight})>[];
  void add(String key, String short) {
    final pct = double.tryParse(c[key]?.toString() ?? '') ?? 0;
    if (pct > 0) badges.add((label: '${pct.toStringAsFixed(0)}% $short', highlight: false));
  }

  add('basic_pathology_discount_percent', 'Basic path');
  add('advanced_pathology_discount_percent', 'Adv. path');
  add('basic_radiology_discount_percent', 'Basic rad');
  add('advanced_radiology_discount_percent', 'Adv. rad');

  final pkg = double.tryParse(
        c['packages_headline_discount_pct']?.toString() ??
            c['package_discount_percent']?.toString() ??
            '',
      ) ??
      0;
  if (pkg > 0) badges.add((label: '${pkg.toStringAsFixed(0)}% Packages', highlight: true));
  return badges;
}

/// One centre per organisation so home/listings don't show near-duplicate branches.
List<Map<String, dynamic>> diversifyLabsByOrganisation(
  List<Map<String, dynamic>> labs, {
  int limit = 4,
}) {
  if (labs.isEmpty || limit <= 0) return const [];
  final seen = <String>{};
  final unique = <Map<String, dynamic>>[];
  final overflow = <Map<String, dynamic>>[];

  for (final lab in labs) {
    final oid = labOrgId(lab);
    final key = (oid != null && oid.isNotEmpty) ? 'org:$oid' : 'centre:${lab['id'] ?? unique.length}';
    if (seen.add(key)) {
      unique.add(lab);
    } else {
      overflow.add(lab);
    }
  }

  if (unique.length >= limit) return unique.take(limit).toList();
  return [...unique, ...overflow].take(limit).toList();
}

List<LabListingRow> groupLabCentres(List<Map<String, dynamic>> centres) {
  final networks = <String, List<Map<String, dynamic>>>{};
  final standalone = <Map<String, dynamic>>[];

  for (final c in centres) {
    final oid = labOrgId(c);
    if (oid != null && oid.isNotEmpty) {
      networks.putIfAbsent(oid, () => []).add(c);
    } else {
      standalone.add(c);
    }
  }

  final rows = <LabListingRow>[];
  for (final entry in networks.entries) {
    final list = entry.value;
    final org = labOrganisation(list.first);
    final title = (org?['name']?.toString().trim().isNotEmpty == true)
        ? org!['name'].toString()
        : labCentreName(list.first);
    rows.add(LabListingRow(
      isNetwork: true,
      title: title,
      centres: list,
      organisation: org,
      hero: list.first,
    ));
  }
  for (final c in standalone) {
    rows.add(LabListingRow(
      isNetwork: false,
      title: labCentreName(c),
      centres: [c],
      hero: c,
    ));
  }
  return rows;
}

/// Same as [filterAndSortLabRows], also telling whether spelling mistakes had to be forgiven.
({List<LabListingRow> rows, bool fuzzy}) filterLabRowsTolerant({
  required List<LabListingRow> rows,
  required String query,
  required bool homeCollectionOnly,
  required String sortKey,
  String? localityId,
  String? cityName,
}) {
  final q = query.trim().toLowerCase();
  bool passesFilters(LabListingRow row) {
    if (homeCollectionOnly && !row.centres.any(labHomeCollection)) return false;
    if (localityId != null && localityId.isNotEmpty) {
      final match = row.centres.any((c) {
        final lid = c['locality_id']?.toString() ??
            (c['locality'] is Map ? (c['locality'] as Map)['id']?.toString() : null);
        return lid == localityId;
      });
      if (!match) return false;
    }
    return true;
  }

  String hayOf(LabListingRow row) => [
        row.title,
        ...row.centres.map((c) => '${c['address'] ?? ''} ${c['name'] ?? ''}'),
        cityName ?? '',
      ].join(' ').toLowerCase();

  var fuzzy = false;
  var result = rows.where((row) {
    if (!passesFilters(row)) return false;
    return q.isEmpty || hayOf(row).contains(q);
  }).toList();
  if (result.isEmpty && q.length >= 4) {
    result = rows.where((row) => passesFilters(row) && fuzzyMatches(hayOf(row), q)).toList();
    fuzzy = result.isNotEmpty;
  }

  result.sort((a, b) {
    final pa = a.primary['is_promoted'] == 1 || a.primary['is_promoted'] == true;
    final pb = b.primary['is_promoted'] == 1 || b.primary['is_promoted'] == true;
    if (pa != pb) return pa ? -1 : 1;
    final an = a.title.toLowerCase();
    final bn = b.title.toLowerCase();
    return sortKey == 'name-desc' ? bn.compareTo(an) : an.compareTo(bn);
  });

  return (rows: result, fuzzy: fuzzy);
}

List<LabListingRow> filterAndSortLabRows({
  required List<LabListingRow> rows,
  required String query,
  required bool homeCollectionOnly,
  required String sortKey,
  String? localityId,
  String? cityName,
}) =>
    filterLabRowsTolerant(
      rows: rows,
      query: query,
      homeCollectionOnly: homeCollectionOnly,
      sortKey: sortKey,
      localityId: localityId,
      cityName: cityName,
    ).rows;

double _labOrder(Object? raw) {
  final n = double.tryParse('${raw ?? ''}') ?? 0;
  return n > 0 ? n : double.infinity;
}

bool _labPromoted(Map<String, dynamic> c) => _flag(c['is_promoted']);

/// The labs list exactly as medislash.in/diagnostics orders it: one row per organisation or
/// standalone centre; manual display order first, then promoted, then name.
List<LabListingRow> websiteLabRows(List<Map<String, dynamic>> centres, {bool descending = false, String cityTitle = ''}) {
  int byName(String a, String b) => descending ? b.toLowerCase().compareTo(a.toLowerCase()) : a.toLowerCase().compareTo(b.toLowerCase());
  int promotedFirst(bool a, bool b) => (b ? 1 : 0) - (a ? 1 : 0);

  final ordered = [...centres]..sort((a, b) {
      final p = promotedFirst(_labPromoted(a), _labPromoted(b));
      return p != 0 ? p : byName(diagnosticLabDisplayTitle(a, cityTitle: cityTitle), diagnosticLabDisplayTitle(b, cityTitle: cityTitle));
    });

  final rows = <({LabListingRow row, double order, bool promoted, String name})>[];
  for (final group in groupLabCentres(ordered)) {
    final first = group.centres.first;
    final hero = group.centres.where(_labPromoted).firstOrNull ?? first;
    final order = group.isNetwork
        ? _labOrder(group.organisation?['display_order'] ?? first['organisation_display_order'] ?? first['display_order'])
        : _labOrder(first['display_order']);
    rows.add((
      row: LabListingRow(isNetwork: group.isNetwork, title: group.title, centres: group.centres, organisation: group.organisation, hero: hero),
      order: order,
      promoted: group.centres.any(_labPromoted),
      name: group.isNetwork ? group.title : diagnosticLabDisplayTitle(first, cityTitle: cityTitle),
    ));
  }
  rows.sort((a, b) {
    if (a.order != b.order) return a.order.compareTo(b.order);
    final p = promotedFirst(a.promoted, b.promoted);
    return p != 0 ? p : byName(a.name, b.name);
  });
  return [for (final r in rows) r.row];
}

/// The centre whose savings stand for a whole organisation (its main centre).
Map<String, dynamic> labSavingsCentre(LabListingRow row) => row.centres.where((c) => c['parent_centre_id'] == null).firstOrNull ?? row.primary;
