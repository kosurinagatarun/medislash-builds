// Patient-facing diagnostic centre pricing — port of website diagnosticCentrePricing.js.

final class CentreTestPricingDisplay {
  const CentreTestPricingDisplay({
    required this.offerLab,
    this.listLab,
    required this.showStrikeLab,
    this.homeOffer,
    this.listHomeStrike,
    required this.showStrikeHome,
    required this.deptDiscountPercent,
  });

  final double offerLab;
  final double? listLab;
  final bool showStrikeLab;
  final double? homeOffer;
  final double? listHomeStrike;
  final bool showStrikeHome;
  final double deptDiscountPercent;
}

final class CentreDiscountMeta {
  const CentreDiscountMeta({
    this.strikeListLabVisit,
    this.strikeListHome,
    this.discountBadgePct,
  });

  final double? strikeListLabVisit;
  final double? strikeListHome;
  final int? discountBadgePct;
}

final class CentrePackagePatientPrices {
  const CentrePackagePatientPrices({
    required this.labVisit,
    required this.homeCollection,
  });

  final double labVisit;
  final double homeCollection;
}

final class CentreTestBookingPrices {
  const CentreTestBookingPrices({
    required this.labVisitPrice,
    required this.homeCollectionPrice,
  });

  final double labVisitPrice;
  final double homeCollectionPrice;
}

double? _numOrNull(dynamic raw) {
  if (raw == null || raw == '') return null;
  if (raw is num) return raw.toDouble();
  return double.tryParse(raw.toString());
}

double _numOrZero(dynamic raw) => _numOrNull(raw) ?? 0;

CentreTestPricingDisplay getCentreTestPricingDisplay(Map<String, dynamic> t) {
  final master = t['test'] is Map ? Map<String, dynamic>.from(t['test'] as Map) : const <String, dynamic>{};
  var offerLab = _numOrZero(t['price'] ?? t['lab_price'] ?? t['effective_price']);
  final deptDiscountPercent = _numOrZero(t['department_discount_percent']);

  double? listDeptLabStrike;
  var strikeDeptLab = false;
  final patientLabRaw = t['patient_lab_visit_price'];
  final patientLab = _numOrNull(patientLabRaw);
  if (patientLab != null) {
    final before = _numOrNull(t['list_lab_visit_price']) ?? offerLab;
    offerLab = patientLab;
    if (before > 0 && offerLab > 0 && before >= offerLab + 0.5) {
      listDeptLabStrike = before;
      strikeDeptLab = true;
    }
  }

  final maxRef = _numOrNull(master['max_price']);
  final minRef = _numOrNull(master['min_price']);
  double? listCatalogue;
  if (maxRef != null && maxRef > 0) listCatalogue = maxRef;
  if (minRef != null && minRef > 0) {
    final existing = listCatalogue;
    listCatalogue = existing == null ? minRef : (existing > minRef ? existing : minRef);
  }

  final strikeCatalogueLab = !strikeDeptLab &&
      listCatalogue != null &&
      offerLab > 0 &&
      listCatalogue >= offerLab + 0.5;

  final listLab = strikeDeptLab ? listDeptLabStrike : (strikeCatalogueLab ? listCatalogue : null);
  final showStrikeLab = strikeDeptLab || strikeCatalogueLab;

  final pivotHomeCandidate = t['home_collection_price'] ?? t['effective_home_collection_price'];
  var homePivot = _numOrNull(pivotHomeCandidate);
  double? homeOffer = homePivot;
  double? listHomeDeptStrike;
  var strikeDeptHome = false;
  final patientHome = _numOrNull(t['patient_home_collection_price']);
  if (patientHome != null) {
    final beforeH = _numOrNull(t['list_home_collection_price']) ?? homePivot;
    homeOffer = patientHome;
    if (beforeH != null && beforeH >= patientHome + 0.5) {
      listHomeDeptStrike = beforeH;
      strikeDeptHome = true;
    }
  }

  final strikeCatalogueHome = !strikeDeptHome &&
      homeOffer != null &&
      listCatalogue != null &&
      listCatalogue >= homeOffer + 0.5;

  final listHomeStrike = strikeDeptHome ? listHomeDeptStrike : (strikeCatalogueHome ? listCatalogue : null);
  final showStrikeHome =
      homeOffer != null && listHomeStrike != null && listHomeStrike >= homeOffer + 0.5;

  return CentreTestPricingDisplay(
    offerLab: offerLab,
    listLab: listLab,
    showStrikeLab: showStrikeLab,
    homeOffer: homeOffer,
    listHomeStrike: listHomeStrike,
    showStrikeHome: showStrikeHome,
    deptDiscountPercent: deptDiscountPercent,
  );
}

String formatInrDigits(double n) {
  if (n.isNaN || n.isInfinite) return '0';
  if ((n % 1).abs() < 0.009) return n.toStringAsFixed(0);
  return n.toStringAsFixed(2);
}

CentreTestBookingPrices getCentreTestBookingPrices(Map<String, dynamic> t) {
  final p = getCentreTestPricingDisplay(t);
  final fallbackHome = _numOrNull(t['home_collection_price'] ?? t['effective_home_collection_price']) ??
      p.offerLab;
  final home = p.homeOffer ?? fallbackHome;
  return CentreTestBookingPrices(
    labVisitPrice: p.offerLab,
    homeCollectionPrice: home,
  );
}

CentreDiscountMeta getCentreTestDiscountDisplayMeta(Map<String, dynamic> t) {
  final p = getCentreTestPricingDisplay(t);
  final strikeListLabVisit = p.showStrikeLab &&
          p.listLab != null &&
          p.offerLab > 0 &&
          p.listLab! >= p.offerLab + 0.5
      ? p.listLab
      : null;
  final strikeListHome = p.showStrikeHome &&
          p.listHomeStrike != null &&
          p.homeOffer != null &&
          p.listHomeStrike! >= p.homeOffer! + 0.5
      ? p.listHomeStrike
      : null;

  int? discountBadgePct;
  if (p.deptDiscountPercent > 0.009) {
    discountBadgePct = p.deptDiscountPercent.round();
  } else {
    final pctLab = strikeListLabVisit != null && p.offerLab > 0 && strikeListLabVisit > 0
        ? (((strikeListLabVisit - p.offerLab) / strikeListLabVisit) * 100).round().clamp(0, 100)
        : 0;
    var pctHome = 0;
    if (strikeListHome != null && p.homeOffer != null && strikeListHome > 0) {
      pctHome = (((strikeListHome - p.homeOffer!) / strikeListHome) * 100).round().clamp(0, 100);
    }
    final m = pctLab > pctHome ? pctLab : pctHome;
    discountBadgePct = m > 0 ? m : null;
  }
  return CentreDiscountMeta(
    strikeListLabVisit: strikeListLabVisit,
    strikeListHome: strikeListHome,
    discountBadgePct: discountBadgePct,
  );
}

CentrePackagePatientPrices getCentrePackagePatientPrices(Map<String, dynamic> pkg) {
  final catalogLab = _numOrZero(pkg['effective_lab_visit_price'] ?? pkg['lab_visit_price']);
  final patientLab = _numOrNull(pkg['patient_lab_visit_price']);
  final labVisit = patientLab ?? catalogLab;

  final catalogHome = _numOrNull(
        pkg['effective_home_collection_price'] ??
            pkg['home_collection_price'] ??
            pkg['lab_visit_price'] ??
            catalogLab,
      ) ??
      catalogLab;
  final patientHome = _numOrNull(pkg['patient_home_collection_price']);
  final homeCollection = patientHome ?? catalogHome;
  return CentrePackagePatientPrices(labVisit: labVisit, homeCollection: homeCollection);
}

CentreDiscountMeta getCentrePackageDiscountDisplayMeta(Map<String, dynamic> pkg) {
  final pp = getCentrePackagePatientPrices(pkg);

  double? strikeListLabVisit = _numOrNull(pkg['strike_lab_visit_package_mrp']);
  if (strikeListLabVisit != null && strikeListLabVisit + 0.25 <= pp.labVisit) {
    strikeListLabVisit = null;
  }
  if (strikeListLabVisit == null) {
    final listLab = _numOrNull(pkg['effective_list_lab_visit_mrp'] ?? pkg['list_lab_visit_mrp']);
    if (listLab != null && listLab >= pp.labVisit + 0.25) {
      strikeListLabVisit = listLab;
    }
  }
  if (strikeListLabVisit == null) {
    final catalogLab = _numOrNull(pkg['effective_lab_visit_price'] ?? pkg['lab_visit_price']);
    if (catalogLab != null && catalogLab >= pp.labVisit + 0.25) {
      strikeListLabVisit = catalogLab;
    }
  }

  double? strikeListHome = _numOrNull(pkg['strike_home_collection_package_mrp']);
  if (strikeListHome != null && strikeListHome + 0.25 <= pp.homeCollection) {
    strikeListHome = null;
  }
  if (strikeListHome == null) {
    final listHome =
        _numOrNull(pkg['effective_list_home_collection_mrp'] ?? pkg['list_home_collection_mrp']);
    if (listHome != null && listHome >= pp.homeCollection + 0.25) {
      strikeListHome = listHome;
    }
  }

  var discountBadgePct = _numOrNull(pkg['discount_badge_pct']);
  if (discountBadgePct != null && discountBadgePct <= 0) discountBadgePct = null;
  if (discountBadgePct == null) {
    final deptPct = _numOrNull(pkg['department_discount_percent']);
    if (deptPct != null && deptPct > 0) discountBadgePct = deptPct;
  }
  if (discountBadgePct == null) {
    var best = 0;
    if (strikeListLabVisit != null && strikeListLabVisit > 0) {
      best = (((strikeListLabVisit - pp.labVisit) / strikeListLabVisit) * 100).round();
    }
    if (strikeListHome != null && strikeListHome > 0) {
      final h = (((strikeListHome - pp.homeCollection) / strikeListHome) * 100).round();
      if (h > best) best = h;
    }
    discountBadgePct = best > 0 ? best.toDouble() : null;
  }

  return CentreDiscountMeta(
    strikeListLabVisit: strikeListLabVisit,
    strikeListHome: strikeListHome,
    discountBadgePct: discountBadgePct?.round(),
  );
}
