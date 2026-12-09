import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:medislashapk/core/location/selected_city_provider.dart' show diagnosticCentreRouteSegment;
import 'package:medislashapk/core/location/user_position.dart';
import 'package:medislashapk/features/labs/data/diagnostic_centre_pricing.dart';
import 'package:medislashapk/features/labs/data/lab_catalog_logic.dart';
import 'package:medislashapk/features/labs/data/lab_offerings_logic.dart';
import 'package:medislashapk/features/labs/presentation/labs_screens.dart' show diagnosticCentresProvider;

/// One lab (the nearest branch of a brand, or an independent lab) that offers what was searched for.
final class LabSearchHit {
  const LabSearchHit({
    required this.centre,
    required this.orgSlug,
    required this.branches,
    required this.km,
    required this.tests,
    required this.packages,
  });

  /// The branch shown: the nearest of its brand.
  final Map<String, dynamic> centre;

  /// Empty for an independent lab.
  final String orgSlug;

  /// How many branches the brand has in this city.
  final int branches;
  final double? km;
  final List<Map<String, dynamic>> tests;
  final List<Map<String, dynamic>> packages;

  /// Lowest price among the matches, or null when none has a price.
  double? get cheapest {
    final prices = [
      for (final t in tests) getCentreTestPricingDisplay(t).offerLab,
      for (final p in packages) getCentrePackagePatientPrices(p).labVisit,
    ].where((p) => p > 0);
    return prices.isEmpty ? null : prices.reduce((a, b) => a < b ? a : b);
  }

  /// Biggest "% off" among the matches.
  double get bestPercent {
    var best = 0.0;
    for (final t in tests) {
      final d = getCentreTestDiscountDisplayMeta(t).discountBadgePct;
      if (d != null && d > best) best = d.toDouble();
    }
    for (final p in packages) {
      final d = getCentrePackageDiscountDisplayMeta(p).discountBadgePct;
      if (d != null && d > best) best = d.toDouble();
    }
    return best;
  }

  bool get hasTests => tests.isNotEmpty;
  bool get hasPackages => packages.isNotEmpty;
}

/// Which branch to ask for each brand: the nearest one (or the first when the phone's position is unknown).
/// Brands share a price list, so one branch per brand answers for all of its branches.
List<({Map<String, dynamic> centre, String slug, int branches, double? km})> pickRepresentatives(
  List<Map<String, dynamic>> centres,
  ({double lat, double lng})? from, {
  int max = 14,
}) {
  final groups = <String, List<Map<String, dynamic>>>{};
  for (final c in centres) {
    final slug = labOrgSlug(c);
    groups.putIfAbsent(slug.isEmpty ? 'lab-${c['id']}' : slug, () => []).add(c);
  }
  final reps = <({Map<String, dynamic> centre, String slug, int branches, double? km})>[];
  for (final e in groups.entries) {
    final ordered = nearestFirst(e.value, from);
    final first = ordered.first;
    reps.add((centre: first, slug: e.key.startsWith('lab-') ? '' : e.key, branches: e.value.length, km: from == null ? null : kmFrom(from, first)));
  }
  reps.sort((a, b) {
    if (a.km == null && b.km == null) return b.branches.compareTo(a.branches);
    if (a.km == null) return 1;
    if (b.km == null) return -1;
    return a.km!.compareTo(b.km!);
  });
  return reps.take(max).toList();
}

/// Every brand's nearest branch that offers [query]: tests and packages, with that branch's own prices.
/// Uses the same price lists and spelling help as a lab's own page, so the numbers match what a patient sees there.
final labSearchProvider = FutureProvider.autoDispose.family<List<LabSearchHit>, String>((ref, query) async {
  final q = query.trim();
  if (q.length < 2) return const [];
  final centres = await ref.watch(diagnosticCentresProvider.future);
  if (centres.isEmpty) return const [];
  // The phone's position helps order the results; do not wait long for it.
  ({double lat, double lng})? from;
  try {
    from = await ref.read(userPositionProvider.future).timeout(const Duration(seconds: 4), onTimeout: () => null);
  } catch (_) {}
  final reps = pickRepresentatives(centres, from);

  Future<LabSearchHit?> ask(({Map<String, dynamic> centre, String slug, int branches, double? km}) r) async {
    final key = diagnosticCentreRouteSegment(r.centre);
    List<Map<String, dynamic>> tests = const [], packages = const [];
    try {
      tests = (await ref.read(centreTestsProvider(CentreTestsQuery(centreId: key, search: q)).future)).items;
    } catch (_) {}
    try {
      packages = (await ref.read(centrePackagesProvider(CentrePackagesQuery(centreId: key, search: q)).future)).items;
    } catch (_) {}
    if (tests.isEmpty && packages.isEmpty) return null;
    return LabSearchHit(centre: r.centre, orgSlug: r.slug, branches: r.branches, km: r.km, tests: tests, packages: packages);
  }

  final hits = await Future.wait(reps.map(ask));
  return [for (final h in hits) if (h != null) h];
});

/// Nearest first, cheapest first, or biggest discount first. Labs with no price go last when sorting by price.
List<LabSearchHit> sortLabHits(List<LabSearchHit> hits, String sort) {
  final list = [...hits];
  int byKm(LabSearchHit a, LabSearchHit b) {
    if (a.km == null && b.km == null) return 0;
    if (a.km == null) return 1;
    if (b.km == null) return -1;
    return a.km!.compareTo(b.km!);
  }

  switch (sort) {
    case 'price':
      list.sort((a, b) {
        final pa = a.cheapest, pb = b.cheapest;
        if (pa == null && pb == null) return byKm(a, b);
        if (pa == null) return 1;
        if (pb == null) return -1;
        final c = pa.compareTo(pb);
        return c != 0 ? c : byKm(a, b);
      });
    case 'discount':
      list.sort((a, b) {
        final c = b.bestPercent.compareTo(a.bestPercent);
        return c != 0 ? c : byKm(a, b);
      });
    default:
      list.sort(byKm);
  }
  return list;
}
