import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/api/nearby_fallback.dart';
import 'package:medislashapk/core/api/website_api.dart';
import 'package:medislashapk/core/bootstrap/app_bootstrap.dart';
import 'package:medislashapk/core/location/selected_city_provider.dart';
import 'package:medislashapk/core/api/catalog_cache.dart';

/// Full city doctor catalog (~1.5k rows). Cached so revisits do not re-download.
final doctorsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final link = ref.keepAlive();
  Timer? disposeTimer;
  ref.onCancel(() {
    disposeTimer?.cancel();
    disposeTimer = Timer(const Duration(minutes: 15), link.close);
  });
  ref.onResume(() => disposeTimer?.cancel());
  ref.onDispose(() => disposeTimer?.cancel());

  final city = ref.watch(selectedCityProvider);
  await ref.watch(appBootstrapProvider.future);
  return cachedList(ref, ApiEndpoints.getDoctors, query: {
    'active': '1',
    'city_id': '${city.id}',
  });
});

/// Small first page shown while the full city catalog is still downloading.
final doctorsFirstPageProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final city = ref.watch(selectedCityProvider);
  await ref.watch(appBootstrapProvider.future);
  return WebsiteApi.getList(ref, ApiEndpoints.getDoctors, query: {
    'active': '1',
    'city_id': '${city.id}',
    'start': '0',
    'end': '24',
  });
});


final doctorDetailProvider =
    FutureProvider.family<Map<String, dynamic>, String>((ref, id) async {
  final trimmed = id.trim();
  if (trimmed.isEmpty) return {};

  Future<Map<String, dynamic>> fetch(String key) async {
    return WebsiteApi.getMap(ref, '${ApiEndpoints.getDoctors}/$key');
  }

  bool looksPopulated(Map<String, dynamic> map) {
    if (map.isEmpty) return false;
    return map['user_id'] != null ||
        map['f_name'] != null ||
        map['slug'] != null ||
        map['id'] != null;
  }

  final primary = await fetch(trimmed);
  if (looksPopulated(primary)) return primary;

  // Legacy `get_doctor/{doctor.id}` often returns null; resolve slug / user_id from list.
  try {
    final list = await ref.read(doctorsProvider.future);
    Map<String, dynamic>? row;
    for (final d in list) {
      if ('${d['id']}' == trimmed ||
          '${d['user_id']}' == trimmed ||
          '${d['slug']}' == trimmed) {
        row = d;
        break;
      }
    }
    if (row != null) {
      final slug = row['slug']?.toString().trim() ?? '';
      final userId = row['user_id']?.toString().trim() ?? '';
      for (final alt in [slug, userId]) {
        if (alt.isEmpty || alt == trimmed) continue;
        final again = await fetch(alt);
        if (looksPopulated(again)) return again;
      }
    }
  } catch (_) {}

  return primary;
});

final departmentsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  await ref.watch(appBootstrapProvider.future);
  final city = ref.read(selectedCityProvider);
  return cachedList(ref, ApiEndpoints.getDepartmentsActive, query: {'city_id': '${city.id}'});
});

final departmentDoctorsProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String>((ref, slugOrId) async {
  await ref.watch(appBootstrapProvider.future);
  final city = ref.read(selectedCityProvider);
  // Website Department.jsx → DoctorsByDeptID uses numeric id with query param `department`
  // (not department_id). Slug URLs must be resolved via get_department_active first.
  var departmentId = slugOrId.trim();
  final looksNumeric = RegExp(r'^\d+$').hasMatch(departmentId);
  if (!looksNumeric) {
    final departments = await ref.watch(departmentsProvider.future);
    Map<String, dynamic>? match;
    for (final d in departments) {
      final seo = d['seo_slug']?.toString();
      final slug = d['slug']?.toString();
      final id = d['id']?.toString();
      if (seo == slugOrId || slug == slugOrId || id == slugOrId) {
        match = d;
        break;
      }
    }
    final resolved = match?['id']?.toString().trim() ?? '';
    if (resolved.isEmpty) return const [];
    departmentId = resolved;
  }
  return WebsiteApi.getList(ref, ApiEndpoints.getDoctors, query: {
    'active': '1',
    'department': departmentId,
    'city_id': '${city.id}',
  });
});

/// Resolve department row for detail title / metadata.
final departmentBySlugProvider =
    FutureProvider.family<Map<String, dynamic>?, String>((ref, slugOrId) async {
  final departments = await ref.watch(departmentsProvider.future);
  for (final d in departments) {
    final seo = d['seo_slug']?.toString();
    final slug = d['slug']?.toString();
    final id = d['id']?.toString();
    if (seo == slugOrId || slug == slugOrId || id == slugOrId) return d;
  }
  return null;
});

final clinicsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  await ref.watch(appBootstrapProvider.future);
  final city = ref.read(selectedCityProvider);
  return cachedList(ref, ApiEndpoints.getClinics, query: {
    'active': '1',
    'city_id': '${city.id}',
  });
});

/// Server text search, used only when the local catalog search found nothing.
/// The API answers with the closest listings (plus `nearby_fallback`) when the
/// text is a known area; otherwise `fallback` is null and callers show their
/// usual empty state.
/// The typed area belongs to another city than the selected one: move the app to that city.
Future<void> _applyCitySwitch(Ref ref, NearbyFallback? fallback) async {
  final id = fallback?.switchCityId;
  if (id == null) return;
  final name = (fallback?.switchCityName ?? '').trim();
  if (ref.read(selectedCityProvider).id == id) return;
  await ref
      .read(selectedCityProvider.notifier)
      .setCity(SelectedCity(id: id, name: name.isEmpty ? 'Hyderabad' : name));
}

final doctorSearchFallbackProvider =
    FutureProvider.autoDispose.family<NearbyList, String>((ref, text) async {
  final city = ref.watch(selectedCityProvider);
  final list = await WebsiteApi.getNearbyList(ref, ApiEndpoints.getDoctors, query: {
    'search': text,
    'active': '1',
    'city_id': '${city.id}',
  });
  await _applyCitySwitch(ref, list.fallback);
  return list;
});

final clinicSearchFallbackProvider =
    FutureProvider.autoDispose.family<NearbyList, String>((ref, text) async {
  final city = ref.watch(selectedCityProvider);
  final list = await WebsiteApi.getNearbyList(ref, ApiEndpoints.getClinics, query: {
    'search': text,
    'active': '1',
    'city_id': '${city.id}',
  });
  await _applyCitySwitch(ref, list.fallback);
  return list;
});

final clinicDetailProvider =
    FutureProvider.family<Map<String, dynamic>, String>((ref, id) async {
  return WebsiteApi.getMap(ref, '${ApiEndpoints.getClinics}/$id');
});

final clinicDoctorsProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String>((ref, clinicIdOrSlug) async {
  await ref.watch(appBootstrapProvider.future);
  // Website DoctorsByClinic uses numeric clinic id from get_clinic, not the URL slug.
  Map<String, dynamic> clinic = {};
  try {
    clinic = await ref.watch(clinicDetailProvider(clinicIdOrSlug).future);
  } catch (_) {}
  final numericId = (clinic['id'] ?? clinicIdOrSlug).toString().trim();
  final clinicName = (clinic['title'] ?? clinic['name'] ?? clinic['clinic_title'] ?? '').toString().trim();
  if (numericId.isEmpty) return const [];
  return WebsiteApi.getList(ref, ApiEndpoints.getDoctors, query: {
    'active': '1',
    'clinic_id': numericId,
    if (clinicName.isNotEmpty) 'search_query': clinicName,
  });
});

final doctorReviewsProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String>((ref, doctorId) async {
  Future<List<Map<String, dynamic>>> fetch({String? doctorIdParam, String? doctIdParam}) async {
    try {
      return await WebsiteApi.getList(
        ref,
        ApiEndpoints.getDoctorReviews,
        query: {
          if (doctorIdParam != null && doctorIdParam.isNotEmpty) 'doctor_id': doctorIdParam,
          if (doctIdParam != null && doctIdParam.isNotEmpty) 'doct_id': doctIdParam,
        },
      );
    } catch (_) {
      return const [];
    }
  }

  // Website DoctorReviews: get_all_doctor_review?doctor_id=<route id>
  var list = await fetch(doctorIdParam: doctorId);
  if (list.isNotEmpty) return list;
  list = await fetch(doctIdParam: doctorId);
  if (list.isNotEmpty) return list;

  // Resolve slug/id → numeric ids and retry (API often keys reviews by user_id).
  try {
    final doctor = await ref.watch(doctorDetailProvider(doctorId).future);
    final candidates = <String>{
      for (final key in ['user_id', 'id', 'doct_id', 'doctor_id', 'slug'])
        if ((doctor[key]?.toString().trim() ?? '').isNotEmpty) doctor[key].toString().trim(),
    }..remove(doctorId);

    for (final id in candidates) {
      list = await fetch(doctorIdParam: id);
      if (list.isNotEmpty) return list;
      list = await fetch(doctIdParam: id);
      if (list.isNotEmpty) return list;
    }
  } catch (_) {}

  return const [];
});
