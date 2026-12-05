import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';

final class SelectedCity {
  const SelectedCity({required this.id, required this.name});

  final int id;
  final String name;

  Map<String, dynamic> toJson() => {'id': id, 'name': name};

  factory SelectedCity.fromJson(Map<String, dynamic> json) => SelectedCity(
        id: (json['id'] as num?)?.toInt() ?? 1,
        name: json['name']?.toString() ?? 'Hyderabad',
      );
}

const _cityPrefsKey = 'selected_city_v1';
const _defaultCity = SelectedCity(id: 1, name: 'Hyderabad');

final selectedCityProvider =
    StateNotifierProvider<SelectedCityNotifier, SelectedCity>((ref) {
  return SelectedCityNotifier(ref);
});

final class SelectedCityNotifier extends StateNotifier<SelectedCity> {
  SelectedCityNotifier(this._ref) : super(_defaultCity) {
    _ready = _load();
  }

  final Ref _ref;
  late final Future<void> _ready;
  bool _isReady = false;

  /// Await before home/list API calls (website loads city on app start).
  Future<void> ensureReady() => _ready;

  bool get isReady => _isReady;

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cityPrefsKey);
    if (raw != null) {
      try {
        final parts = raw.split('|');
        if (parts.length == 2) {
          state = SelectedCity(id: int.parse(parts[0]), name: parts[1]);
          _isReady = true;
          return;
        }
      } catch (_) {}
    }
    // Unblock home immediately with default; refine city in background.
    _isReady = true;
    unawaited(_refineCityFromApi());
  }

  Future<void> _refineCityFromApi() async {
    try {
      final res = await _ref.read(apiClientProvider).get(ApiEndpoints.getCurrentCity);
      final data = res.mapData;
      if (data == null) return;
      state = SelectedCity(
        id: (data['city_id'] as num?)?.toInt() ?? 1,
        name: data['city']?.toString() ?? 'Hyderabad',
      );
      await _persist();
    } catch (_) {}
  }

  Future<void> setCity(SelectedCity city) async {
    state = city;
    await _persist();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cityPrefsKey, '${state.id}|${state.name}');
  }
}

/// Mirrors website `patientEntityPaths.js` — prefer slug, then user_id (never bare doctor row id when user_id exists).
/// Numeric doctor row ids (e.g. 3061) return null from `get_doctor/{id}` and omit `branches`.
String doctorRouteSegment(Map<String, dynamic> row) {
  final slug = row['slug']?.toString().trim();
  if (slug != null && slug.isNotEmpty) return slug;
  final userId = row['user_id']?.toString().trim();
  if (userId != null && userId.isNotEmpty && userId != 'null') return userId;
  return row['id']?.toString() ?? '';
}

String diagnosticCentreRouteSegment(Map<String, dynamic> row) {
  final slug = row['slug']?.toString();
  if (slug != null && slug.isNotEmpty) return slug;
  return row['id']?.toString() ?? '';
}

String departmentRouteSegment(Map<String, dynamic> row) {
  final slug = row['seo_slug']?.toString() ?? row['slug']?.toString();
  if (slug != null && slug.isNotEmpty) return slug;
  return row['id']?.toString() ?? '';
}

String clinicRouteSegment(Map<String, dynamic> row) {
  final slug = row['slug']?.toString();
  if (slug != null && slug.isNotEmpty) return slug;
  return row['id']?.toString() ?? '';
}

String doctorUserId(Map<String, dynamic> row, {String? fallback}) {
  final userId = row['user_id'];
  if (userId != null) return userId.toString();
  return fallback ?? row['id']?.toString() ?? '';
}
