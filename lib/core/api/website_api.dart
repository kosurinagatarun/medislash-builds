import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_response.dart';
import 'package:medislashapk/core/api/nearby_fallback.dart';

/// Mirrors website `ApiControllers.js` GET helpers — same endpoints, same `data` extraction.
abstract final class WebsiteApi {
  static Future<ApiResponse> get(
    Ref ref,
    String endpoint, {
    Map<String, dynamic>? query,
    bool auth = false,
  }) {
    return ref.read(apiClientProvider).get(endpoint, query: query, auth: auth);
  }

  static Future<List<Map<String, dynamic>>> getList(
    Ref ref,
    String endpoint, {
    Map<String, dynamic>? query,
    bool auth = false,
  }) async {
    final res = await get(ref, endpoint, query: query, auth: auth);
    assertNoSessionExpired(res);
    return res.listData;
  }

  /// A list request that can run later without touching [ref] again.
  static Future<List<Map<String, dynamic>>> Function() listRequest(
    Ref ref,
    String endpoint, {
    Map<String, dynamic>? query,
  }) {
    final client = ref.read(apiClientProvider);
    return () async {
      final res = await client.get(endpoint, query: query);
      assertNoSessionExpired(res);
      return res.listData;
    };
  }

  /// Like [getList] but keeps the `nearby_fallback` block next to the rows.
  static Future<NearbyList> getNearbyList(
    Ref ref,
    String endpoint, {
    Map<String, dynamic>? query,
    bool auth = false,
  }) async {
    final res = await get(ref, endpoint, query: query, auth: auth);
    assertNoSessionExpired(res);
    return NearbyList(rows: res.listData, fallback: res.nearbyFallback);
  }

  static Future<Map<String, dynamic>> getMap(
    Ref ref,
    String endpoint, {
    Map<String, dynamic>? query,
    bool auth = false,
  }) async {
    final res = await get(ref, endpoint, query: query, auth: auth);
    assertNoSessionExpired(res);
    return res.mapData ?? {};
  }

  /// Same as website `assertNoSessionExpired(res)`.
  static void assertNoSessionExpired(ApiResponse res) {
    if (res.sessionExpired) {
      throw SessionExpiredException(res.message ?? 'Session expired. Please log in again.');
    }
  }
}
