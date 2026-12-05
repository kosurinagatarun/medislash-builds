import 'package:medislashapk/core/location/selected_city_provider.dart';
import 'package:medislashapk/features/book/data/hospital_display_title.dart';

/// One listing card — mirrors website `groupClinicsForDisplay.js`.
final class HospitalListingRow {
  const HospitalListingRow({
    required this.isNetwork,
    required this.title,
    required this.count,
    required this.route,
    required this.centres,
    required this.hero,
    required this.savingsItem,
    required this.imageUrl,
    required this.isPromoted,
    this.address,
    this.area,
    this.displayOrder = double.infinity,
    this.distanceKm,
  });

  final bool isNetwork;
  final String title;
  final int count;
  final String route;
  final List<Map<String, dynamic>> centres;
  final Map<String, dynamic> hero;
  final Map<String, dynamic> savingsItem;
  final String imageUrl;
  final bool isPromoted;
  final String? address;
  final String? area;
  final double displayOrder;
  final double? distanceKm;
}

double _orderVal(num? raw) {
  final n = (raw ?? 0).toDouble();
  return n > 0 ? n : double.infinity;
}

bool _promoted(Map<String, dynamic> c) {
  final v = c['is_promoted'];
  return v == true || v == 1 || v == '1';
}

String? _orgIdOf(Map<String, dynamic> c) {
  final org = c['organisation'];
  if (org is Map) {
    final id = (org['id'] ?? org['slug'])?.toString().trim();
    if (id != null && id.isNotEmpty) return id;
  }
  final flat = (c['organisation_id'] ?? c['organisation_slug'])?.toString().trim();
  if (flat != null && flat.isNotEmpty && flat != 'null') return flat;
  return null;
}

String _orgSlug(Map<String, dynamic> hero, String fallback) {
  final org = hero['organisation'];
  if (org is Map) {
    final s = org['slug']?.toString().trim();
    if (s != null && s.isNotEmpty) return s;
  }
  final flat = hero['organisation_slug']?.toString().trim();
  if (flat != null && flat.isNotEmpty) return flat;
  return fallback;
}

String _orgName(Map<String, dynamic> hero) {
  final org = hero['organisation'];
  if (org is Map) {
    final s = org['name']?.toString().trim();
    if (s != null && s.isNotEmpty) return s;
  }
  final flat = hero['organisation_name']?.toString().trim();
  if (flat != null && flat.isNotEmpty) return flat;
  return hospitalBranchDisplayTitle(hero);
}

double _orgDisplayOrder(List<Map<String, dynamic>> centres) {
  var best = 0.0;
  for (final c in centres) {
    final flat = num.tryParse(c['organisation_display_order']?.toString() ?? '') ?? 0;
    if (flat > best) best = flat.toDouble();
    final org = c['organisation'];
    if (org is Map) {
      final nested = num.tryParse(org['display_order']?.toString() ?? '') ?? 0;
      if (nested > best) best = nested.toDouble();
    }
  }
  return _orderVal(best);
}

/// Group + sort clinics like medislash.in/hospitals.
List<HospitalListingRow> groupClinicsForDisplay(
  List<Map<String, dynamic>> clinics, {
  String sortBy = 'relevance',
  String? cityTitle,
}) {
  final networks = <String, List<Map<String, dynamic>>>{};
  final standalone = <Map<String, dynamic>>[];

  for (final c in clinics) {
    final oid = _orgIdOf(c);
    if (oid != null) {
      networks.putIfAbsent(oid, () => []).add(c);
    } else {
      standalone.add(c);
    }
  }

  final rows = <HospitalListingRow>[];

  for (final entry in networks.entries) {
    final list = entry.value;
    final hero = pickClinicHeroCentre(list);
    final savings = pickClinicSavingsCentre(list);
    final displayOrder = _orgDisplayOrder(list);

    double? minDist;
    for (final c in list) {
      final d = double.tryParse(c['distance']?.toString() ?? '');
      if (d != null && d.isFinite) {
        minDist = minDist == null ? d : (d < minDist ? d : minDist);
      }
    }

    final name = _orgName(hero);
    final slug = _orgSlug(hero, entry.key);
    final cityBit = (cityTitle != null && cityTitle.trim().isNotEmpty)
        ? ' in ${cityTitle.trim()}'
        : '';
    rows.add(
      HospitalListingRow(
        isNetwork: true,
        title: name.isEmpty ? 'Hospital network' : name,
        count: list.length,
        route: '/hospitals/org/$slug',
        centres: list,
        hero: hero,
        savingsItem: savings,
        // As on the website: the organisation logo when there is one.
        imageUrl: hospitalListingImageUrl(hero: hero, isNetworkMulti: true, centres: list),
        isPromoted: list.any(_promoted),
        address: null,
        area: 'Available locations (${list.length}$cityBit)',
        displayOrder: displayOrder,
        distanceKm: minDist,
      ),
    );
  }

  for (final c in standalone) {
    rows.add(
      HospitalListingRow(
        isNetwork: false,
        title: hospitalBranchDisplayTitle(c),
        count: 1,
        route: '/hospital/${Uri.encodeComponent(hospitalBranchDisplayTitle(c))}/${clinicRouteSegment(c)}',
        centres: [c],
        hero: c,
        savingsItem: c,
        imageUrl: hospitalListingImageUrl(hero: c, isNetworkMulti: false),
        isPromoted: _promoted(c),
        address: hospitalAddressLine(c),
        area: hospitalAreaLine(c) ?? cityTitle,
        displayOrder: _orderVal(c['display_order']),
        distanceKm: double.tryParse(c['distance']?.toString() ?? ''),
      ),
    );
  }

  // 'nearest' = pure distance order (nearby-search fallback): no promoted-first.
  final nearest = sortBy == 'nearest';
  final isDistance =
      nearest || sortBy == 'distance-asc' || sortBy == 'distance-desc';
  rows.sort((a, b) {
    if (isDistance) {
      if (!nearest) {
        final pa = (b.isPromoted ? 1 : 0) - (a.isPromoted ? 1 : 0);
        if (pa != 0) return pa;
      }
      final da = a.distanceKm ?? double.infinity;
      final db = b.distanceKm ?? double.infinity;
      if (da != db) {
        return sortBy == 'distance-desc' ? db.compareTo(da) : da.compareTo(db);
      }
      if (a.displayOrder != b.displayOrder) {
        return a.displayOrder.compareTo(b.displayOrder);
      }
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    }
    // Default: manual display_order, then promoted, then name.
    if (a.displayOrder != b.displayOrder) {
      return a.displayOrder.compareTo(b.displayOrder);
    }
    final pa = (b.isPromoted ? 1 : 0) - (a.isPromoted ? 1 : 0);
    if (pa != 0) return pa;
    if (sortBy == 'name-desc') {
      return b.title.toLowerCase().compareTo(a.title.toLowerCase());
    }
    return a.title.toLowerCase().compareTo(b.title.toLowerCase());
  });

  return rows;
}
