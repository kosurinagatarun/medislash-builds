import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/features/labs/data/diagnostic_centre_pricing.dart';

const int kTestsPageSize = 24;
const int kPackagesPageSize = 8;

final class LabOfferingsPage {
  const LabOfferingsPage({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.perPage,
    required this.total,
    this.categoryOptions = const [],
    this.notice,
  });

  final List<Map<String, dynamic>> items;
  final int currentPage;
  final int lastPage;
  final int perPage;
  final int total;
  final List<String> categoryOptions;

  /// Set when the server fixed a spelling mistake: "Showing results for “…” (you typed “…”)".
  final String? notice;

  static LabOfferingsPage empty({int page = 1, int perPage = kTestsPageSize}) =>
      LabOfferingsPage(
        items: const [],
        currentPage: page,
        lastPage: 1,
        perPage: perPage,
        total: 0,
      );
}

final class CentreTestsQuery {
  const CentreTestsQuery({
    required this.centreId,
    this.page = 1,
    this.search = '',
    this.category = '',
    this.sort = 'name_asc',
  });

  final String centreId;
  final int page;
  final String search;
  final String category;
  final String sort;

  @override
  bool operator ==(Object other) =>
      other is CentreTestsQuery &&
      other.centreId == centreId &&
      other.page == page &&
      other.search == search &&
      other.category == category &&
      other.sort == sort;

  @override
  int get hashCode => Object.hash(centreId, page, search, category, sort);
}

final class CentrePackagesQuery {
  const CentrePackagesQuery({
    required this.centreId,
    this.page = 1,
    this.search = '',
    this.category = '',
    this.sort = 'name_asc',
  });

  final String centreId;
  final int page;
  final String search;
  final String category;
  final String sort;

  @override
  bool operator ==(Object other) =>
      other is CentrePackagesQuery &&
      other.centreId == centreId &&
      other.page == page &&
      other.search == search &&
      other.category == category &&
      other.sort == sort;

  @override
  int get hashCode => Object.hash(centreId, page, search, category, sort);
}

LabOfferingsPage parseOfferingsResponse({
  required List<Map<String, dynamic>> items,
  Map<String, dynamic>? meta,
  List<String> categoryOptions = const [],
  required int fallbackPage,
  required int fallbackPerPage,
  String? notice,
}) {
  final current = int.tryParse(meta?['current_page']?.toString() ?? '') ?? fallbackPage;
  final last = int.tryParse(meta?['last_page']?.toString() ?? '') ?? 1;
  final per = int.tryParse(meta?['per_page']?.toString() ?? '') ?? fallbackPerPage;
  final total = int.tryParse(meta?['total']?.toString() ?? '') ?? items.length;
  return LabOfferingsPage(
    items: items,
    currentPage: current,
    lastPage: last < 1 ? 1 : last,
    perPage: per,
    total: total,
    categoryOptions: categoryOptions,
    notice: notice,
  );
}

List<Map<String, dynamic>> sortTestsByPrice(List<Map<String, dynamic>> items, String sort) {
  if (!sort.startsWith('price')) return items;
  final list = [...items];
  final desc = sort.endsWith('_desc');
  list.sort((a, b) {
    final pa = getCentreTestPricingDisplay(a).offerLab;
    final pb = getCentreTestPricingDisplay(b).offerLab;
    return desc ? pb.compareTo(pa) : pa.compareTo(pb);
  });
  return list;
}

List<Map<String, dynamic>> sortPackagesClientSide(
  List<Map<String, dynamic>> items,
  String sort,
) {
  final list = [...items];
  if (sort.startsWith('price')) {
    final desc = sort.endsWith('_desc');
    list.sort((a, b) {
      final pa = getCentrePackagePatientPrices(a).labVisit;
      final pb = getCentrePackagePatientPrices(b).labVisit;
      return desc ? pb.compareTo(pa) : pa.compareTo(pb);
    });
    return list;
  }
  if (sort == 'name_desc') {
    list.sort((a, b) => packageDisplayName(b).compareTo(packageDisplayName(a)));
  } else {
    list.sort((a, b) => packageDisplayName(a).compareTo(packageDisplayName(b)));
  }
  return list;
}

String testDisplayName(Map<String, dynamic> t) =>
    (t['test_name'] ?? t['name'] ?? 'Test').toString().trim();

String testDisplayCode(Map<String, dynamic> t) {
  final code = t['test_code'] ?? t['code'] ?? (t['test'] is Map ? (t['test'] as Map)['code'] : null);
  return code?.toString() ?? '';
}

String testCategoryLabel(Map<String, dynamic> t) {
  final nested = t['test'];
  if (nested is Map) {
    final cat = nested['category'];
    if (cat is Map && cat['name'] != null) return cat['name'].toString();
    if (nested['category_name'] != null) return nested['category_name'].toString();
  }
  return t['category_name']?.toString() ??
      t['category']?.toString() ??
      '';
}

String packageDisplayName(Map<String, dynamic> p) {
  final nested = p['package'];
  if (nested is Map && nested['name'] != null) return nested['name'].toString();
  return (p['package_name'] ?? p['name'] ?? 'Package').toString();
}

String packageCategoryLabel(Map<String, dynamic> p) {
  final nested = p['package'];
  if (nested is Map) {
    final cat = nested['category'];
    if (cat is Map && cat['name'] != null) return cat['name'].toString();
  }
  return p['category_name']?.toString() ?? '';
}

Map<String, dynamic>? packageNestedMap(Map<String, dynamic> p) {
  final nested = p['package'];
  if (nested is Map<String, dynamic>) return nested;
  if (nested is Map) return Map<String, dynamic>.from(nested);
  return null;
}

String packageDescriptionHtml(Map<String, dynamic> p) {
  final nested = packageNestedMap(p);
  return (nested?['description'] ?? p['description'] ?? '').toString().trim();
}

String packageInstructions(Map<String, dynamic> p) {
  final nested = packageNestedMap(p);
  return (nested?['instructions'] ?? p['instructions'] ?? '').toString().trim();
}

/// Brochure-style included sections from API `included_outline` (full item list).
final class PackageOutlineSection {
  const PackageOutlineSection({required this.title, required this.lines});
  final String title;
  final List<String> lines;
}

List<PackageOutlineSection> packageIncludedOutline(Map<String, dynamic> p) {
  final nested = packageNestedMap(p);
  final raw = nested?['included_outline'] ?? p['included_outline'];
  if (raw is! List) return const [];
  final sections = <PackageOutlineSection>[];
  for (final entry in raw) {
    if (entry is! Map) continue;
    final title = (entry['title'] ?? '').toString().trim();
    final linesRaw = entry['lines'];
    final lines = <String>[];
    if (linesRaw is List) {
      for (final line in linesRaw) {
        final text = line.toString().trim();
        if (text.isNotEmpty) lines.add(text);
      }
    }
    if (title.isEmpty && lines.isEmpty) continue;
    sections.add(PackageOutlineSection(
      title: title.isNotEmpty ? title : 'Included',
      lines: lines,
    ));
  }
  return sections;
}

List<Map<String, dynamic>> packageLinkedTests(Map<String, dynamic> p) {
  final nested = packageNestedMap(p);
  final raw = nested?['tests'] ?? p['tests'];
  if (raw is! List) return const [];
  return [
    for (final t in raw)
      if (t is Map<String, dynamic>)
        t
      else if (t is Map)
        Map<String, dynamic>.from(t),
  ];
}

int packageIncludedItemCount(Map<String, dynamic> p) {
  final outline = packageIncludedOutline(p);
  if (outline.isNotEmpty) {
    return outline.fold<int>(0, (sum, s) => sum + s.lines.length);
  }
  return packageLinkedTests(p).length;
}

List<String> packageCategoryOptionsFromItems(List<Map<String, dynamic>> items) {
  final set = <String>{};
  for (final p in items) {
    final label = packageCategoryLabel(p).trim();
    if (label.isNotEmpty) set.add(label);
  }
  final list = set.toList()..sort();
  return list;
}

final centreTestsProvider =
    FutureProvider.family<LabOfferingsPage, CentreTestsQuery>((ref, q) async {
  final priceSort = q.sort.startsWith('price');
  final perPage = priceSort ? 120 : kTestsPageSize;
  final query = <String, dynamic>{
    'page': '${q.page}',
    'per_page': '$perPage',
  };
  final search = q.search.trim();
  if (search.isNotEmpty) query['search'] = search;
  if (q.category.trim().isNotEmpty) query['category'] = q.category.trim();
  if (!priceSort) query['sort'] = q.sort;

  final res = await ref.read(apiClientProvider).get(
        ApiEndpoints.diagnosticCentreTests(q.centreId),
        query: query,
      );
  var items = res.listData;
  if (priceSort) items = sortTestsByPrice(items, q.sort);
  final cats = [...res.categoryOptions]..sort();
  return parseOfferingsResponse(
    items: items,
    meta: res.meta,
    categoryOptions: cats,
    fallbackPage: q.page,
    fallbackPerPage: perPage,
    notice: res.nearbyFallback?.notice('tests'),
  );
});

final centrePackagesProvider =
    FutureProvider.family<LabOfferingsPage, CentrePackagesQuery>((ref, q) async {
  final query = <String, dynamic>{
    'page': '${q.page}',
    'per_page': '$kPackagesPageSize',
  };
  final search = q.search.trim();
  if (search.isNotEmpty) query['search'] = search;
  if (q.category.trim().isNotEmpty) query['category'] = q.category.trim();

  final res = await ref.read(apiClientProvider).get(
        ApiEndpoints.diagnosticCentrePackages(q.centreId),
        query: query,
      );
  final items = sortPackagesClientSide(res.listData, q.sort);
  final cats = packageCategoryOptionsFromItems(items);
  return parseOfferingsResponse(
    items: items,
    meta: res.meta,
    categoryOptions: cats,
    fallbackPage: q.page,
    fallbackPerPage: kPackagesPageSize,
    notice: res.nearbyFallback?.notice('packages'),
  );
});

final class SuggestedSlotsQuery {
  const SuggestedSlotsQuery({required this.centreId, required this.dateYmd});
  final String centreId;
  final String dateYmd;

  @override
  bool operator ==(Object other) =>
      other is SuggestedSlotsQuery && other.centreId == centreId && other.dateYmd == dateYmd;

  @override
  int get hashCode => Object.hash(centreId, dateYmd);
}

final class SuggestedSlotsResult {
  const SuggestedSlotsResult({required this.slots, required this.booked});
  final List<String> slots;
  final Set<String> booked;

  List<String> get available => [
        for (final s in slots)
          if (!booked.contains(s)) s,
      ];
}

/// Full unpaginated catalogues for cart price sync (large per_page).
Future<({List<Map<String, dynamic>> tests, List<Map<String, dynamic>> packages})>
    fetchCentreCataloguesForSync(ApiClient client, String centreId) async {
  final testsRes = await client.get(
    ApiEndpoints.diagnosticCentreTests(centreId),
    query: const {'page': '1', 'per_page': '500'},
  );
  final pkgsRes = await client.get(
    ApiEndpoints.diagnosticCentrePackages(centreId),
    query: const {'page': '1', 'per_page': '200'},
  );
  return (tests: testsRes.listData, packages: pkgsRes.listData);
}

final suggestedSlotsProvider =
    FutureProvider.family<SuggestedSlotsResult, SuggestedSlotsQuery>((ref, q) async {
  try {
    final res = await ref.read(apiClientProvider).get(
          ApiEndpoints.diagnosticSuggestedSlots(q.centreId),
          query: {'date': q.dateYmd},
        );
    final data = res.mapData ?? (res.data is Map ? Map<String, dynamic>.from(res.data as Map) : <String, dynamic>{});
    final rawSlots = data['slots'];
    final rawBooked = data['booked_slots'];
    final slots = <String>[
      if (rawSlots is List)
        for (final s in rawSlots)
          if ('$s'.trim().isNotEmpty) '$s'.trim(),
    ];
    final booked = <String>{
      if (rawBooked is List)
        for (final s in rawBooked)
          if ('$s'.trim().isNotEmpty) '$s'.trim(),
    };
    if (slots.isEmpty) {
      return const SuggestedSlotsResult(
        slots: ['09:00 AM', '10:00 AM', '11:00 AM', '12:00 PM', '02:00 PM', '04:00 PM', '06:00 PM'],
        booked: {},
      );
    }
    return SuggestedSlotsResult(slots: slots, booked: booked);
  } catch (_) {
    return const SuggestedSlotsResult(
      slots: ['09:00 AM', '10:00 AM', '11:00 AM', '12:00 PM', '02:00 PM', '04:00 PM', '06:00 PM'],
      booked: {},
    );
  }
});
