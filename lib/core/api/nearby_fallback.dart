/// Top-level `nearby_fallback` block returned by `get_doctor` / `get_clinic`
/// when a text search matched nothing but is a known area. Rows in that
/// response are the closest listings to that area (each with `distance` in km,
/// measured from the searched area, not from the user).
///
/// The same class also carries the top-level `smart_search` block (a phrase like
/// "cardiologist in miyapur" that the server understood as specialty + area); see
/// [NearbyFallback.fromResponse]. For that kind rows are normal results, so no
/// per-row distance label is shown.
final class NearbyFallback {
  const NearbyFallback({
    required this.searched,
    required this.place,
    required this.radiusKm,
    this.specialty = '',
    this.smartMode,
    this.switchCityId,
    this.switchCityName,
    this.corrected,
  });

  final String searched;
  final String place;
  final num radiusKm;

  /// Specialty the server understood (e.g. `Cardiology`), or empty.
  final String specialty;

  /// `in_area` or `specialty` for a smart result; null for the nearby kind.
  final String? smartMode;

  /// City the server moved the search to (the typed area belongs there), or null.
  final int? switchCityId;
  final String? switchCityName;

  bool get switchesCity => switchCityId != null;

  /// What the server understood after fixing spelling mistakes (e.g. `Cardiology in Miyapur`), or null.
  final String? corrected;

  bool get isNearby => smartMode == null;

  /// Reads the `nearby_fallback`, `smart_search` and `city_switch` blocks of a list response.
  static NearbyFallback? fromResponse(Map<dynamic, dynamic> json) {
    final nearby = NearbyFallback.fromJson(json['nearby_fallback']);
    final smart = json['smart_search'];
    final specialty =
        (smart is Map ? smart['specialty'] : null)?.toString().trim() ?? '';
    final correctedRaw =
        (smart is Map ? smart['corrected'] : null)?.toString().trim();
    final corrected =
        (correctedRaw == null || correctedRaw.isEmpty) ? null : correctedRaw;
    final cs = json['city_switch'];
    final csId = cs is Map ? int.tryParse(cs['id']?.toString() ?? '') : null;
    final csName = cs is Map ? cs['title']?.toString().trim() : null;

    NearbyFallback? base;
    if (nearby != null) {
      base = specialty.isEmpty ? nearby : nearby.withSpecialty(specialty);
    } else if (smart is Map && smart['applied'] == true) {
      final mode = smart['mode']?.toString() ?? '';
      if (mode == 'in_area' || mode == 'specialty') {
        base = NearbyFallback(
          searched: smart['searched']?.toString().trim() ?? '',
          place: smart['place']?.toString().trim() ?? '',
          radiusKm: 0,
          specialty: specialty,
          smartMode: mode,
        );
      }
    }
    if (base != null && corrected != null) base = base.withCorrected(corrected);

    // Plain spelling fix ("apolo hospital" -> "apollo"): the list is the corrected search.
    final meta = json['search_meta'];
    if (base == null &&
        meta is Map &&
        meta['match_type'] == 'nearest' &&
        (meta['effective_query']?.toString().trim() ?? '').isNotEmpty) {
      base = NearbyFallback(
        searched: meta['original_query']?.toString().trim() ?? '',
        place: '',
        radiusKm: 0,
        smartMode: 'spell',
        corrected: meta['effective_query'].toString().trim(),
      );
    }
    if (csId == null || csId <= 0) return base;
    base ??= const NearbyFallback(searched: '', place: '', radiusKm: 0, smartMode: 'city');
    return base.withCity(csId, csName);
  }

  NearbyFallback withCity(int id, String? name) => NearbyFallback(
        searched: searched,
        place: place,
        radiusKm: radiusKm,
        specialty: specialty,
        smartMode: smartMode,
        switchCityId: id,
        switchCityName: name,
        corrected: corrected,
      );

  NearbyFallback withCorrected(String value) => NearbyFallback(
        searched: searched,
        place: place,
        radiusKm: radiusKm,
        specialty: specialty,
        smartMode: smartMode,
        switchCityId: switchCityId,
        switchCityName: switchCityName,
        corrected: value,
      );

  NearbyFallback withSpecialty(String value) => NearbyFallback(
        searched: searched,
        place: place,
        radiusKm: radiusKm,
        specialty: value,
        smartMode: smartMode,
        switchCityId: switchCityId,
        switchCityName: switchCityName,
        corrected: corrected,
      );

  /// Returns null unless the block is present and `applied` is true.
  static NearbyFallback? fromJson(dynamic raw) {
    if (raw is! Map || raw['applied'] != true) return null;
    final searched = raw['searched']?.toString().trim() ?? '';
    var place = raw['place']?.toString().trim() ?? '';
    if (place.isEmpty) place = searched;
    final radius = num.tryParse(raw['radius_km']?.toString() ?? '');
    if (place.isEmpty || radius == null) return null;
    return NearbyFallback(
      searched: searched.isEmpty ? place : searched,
      place: place,
      radiusKm: radius,
      specialty: raw['specialty']?.toString().trim() ?? '',
    );
  }

  String get _radius =>
      radiusKm == radiusKm.roundToDouble() ? '${radiusKm.round()}' : '$radiusKm';

  /// [kind] is `hospitals` or `doctors`.
  String notice(String kind) {
    final moved = (switchCityName ?? '').isEmpty ? '' : 'Switched to $switchCityName. ';
    return moved + _baseNotice(kind);
  }

  String _baseNotice(String kind) {
    final spec = specialty.isEmpty ? '' : '$specialty ';
    final fixed = corrected != null &&
        smartMode != 'spell' &&
        corrected!.toLowerCase() != searched.toLowerCase();
    final typed = fixed ? ' (you typed “$searched”)' : '';
    if (smartMode == 'spell') {
      return 'Showing results for “$corrected” (you typed “$searched”)';
    }
    if (smartMode == 'city') {
      return (switchCityName ?? '').isEmpty ? '' : 'Showing $kind in $switchCityName';
    }
    final forText = fixed ? '' : ' for “$searched”';
    if (smartMode == 'in_area' && place.isNotEmpty) {
      return 'Showing $spec$kind in $place$forText$typed';
    }
    if (smartMode != null) {
      return 'Showing $spec$kind$forText$typed';
    }
    if (spec.isNotEmpty) {
      return 'No $spec$kind found in $place. Showing the closest $spec$kind, nearest first (within $_radius km)$typed';
    }
    return 'No results for “$searched”. Showing the closest $kind to $place (within $_radius km)';
  }

  /// `1.6 km from Safilguda`, or null when the row carries no usable distance.
  String? distanceLabelKm(double? km) {
    if (!isNearby) return null;
    if (km == null || !km.isFinite || km < 0) return null;
    return '${km.toStringAsFixed(1)} km from $place';
  }

  String? distanceLabel(Map<String, dynamic> row) =>
      distanceLabelKm(double.tryParse(row['distance']?.toString() ?? ''));
}

/// A list response together with its optional [NearbyFallback] block.
final class NearbyList {
  const NearbyList({required this.rows, this.fallback});

  final List<Map<String, dynamic>> rows;
  final NearbyFallback? fallback;

  static const empty = NearbyList(rows: []);

  /// Only a response that actually applied the fallback is useful to callers
  /// that already searched the full catalog locally.
  List<Map<String, dynamic>> get fallbackRows =>
      fallback == null ? const [] : rows;
}
