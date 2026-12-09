import 'package:medislashapk/core/api/nearby_fallback.dart';

/// Normalized API envelope matching Laravel v1 responses.
final class ApiResponse {
  const ApiResponse({
    required this.status,
    this.response,
    this.message,
    this.data,
    this.token,
    this.isNewUser = false,
    this.sessionExpired = false,
    this.meta,
    this.categoryOptions = const [],
    this.id,
    this.orderNumber,
    this.collectionOtp,
    this.nearbyFallback,
    this.raw,
  });

  final bool status;
  final dynamic response;
  final String? message;
  final dynamic data;
  final String? token;
  final bool isNewUser;
  final bool sessionExpired;
  final Map<String, dynamic>? meta;
  final List<String> categoryOptions;

  /// Top-level create id (diagnostic-orders, appointments, etc. often put `id` here).
  final dynamic id;
  final String? orderNumber;
  final String? collectionOtp;

  /// Set by `get_doctor` / `get_clinic` when a text search fell back to nearby results.
  final NearbyFallback? nearbyFallback;

  /// The whole JSON body, for answers that carry extra fields such as `msg`.
  final Map<String, dynamic>? raw;

  factory ApiResponse.fromJson(Map<String, dynamic> json) {
    final explicitStatus = json['status'];
    final responseCode = json['response'];
    final success = explicitStatus == true ||
        (explicitStatus != false &&
            (responseCode == 200 || responseCode == '200'));

    Map<String, dynamic>? meta;
    final rawMeta = json['meta'];
    if (rawMeta is Map<String, dynamic>) {
      meta = rawMeta;
    } else if (rawMeta is Map) {
      meta = Map<String, dynamic>.from(rawMeta);
    }

    final categoryOptions = <String>[];
    final rawCats = json['category_options'];
    if (rawCats is List) {
      for (final c in rawCats) {
        final s = c?.toString().trim() ?? '';
        if (s.isNotEmpty) categoryOptions.add(s);
      }
    }

    return ApiResponse(
      status: success,
      response: json['response'],
      message: (json['message'] ?? json['msg'])?.toString(),
      data: json['data'],
      token: json['token']?.toString(),
      isNewUser: json['is_new_user'] == true,
      sessionExpired: json['sessionExpired'] == true,
      meta: meta,
      categoryOptions: categoryOptions,
      id: json['id'],
      orderNumber: json['order_number']?.toString(),
      collectionOtp: json['collection_otp']?.toString(),
      nearbyFallback: NearbyFallback.fromResponse(json),
      raw: json,
    );
  }

  bool get isSuccessful => status || response == 200 || response == '200';

  /// Resolves created resource id from top-level or nested `data` (website `res.id` shape).
  String? get createdId {
    final top = id?.toString().trim();
    if (top != null && top.isNotEmpty) return top;
    final nested = mapData?['id'] ?? mapData?['order_id'];
    final s = nested?.toString().trim();
    if (s != null && s.isNotEmpty) return s;
    if (data is num || data is String) {
      final bare = data.toString().trim();
      if (bare.isNotEmpty) return bare;
    }
    return null;
  }

  List<Map<String, dynamic>> get listData {
    final raw = data;
    if (raw is List) {
      return [
        for (final item in raw)
          if (item is Map<String, dynamic>)
            item
          else if (item is Map)
            Map<String, dynamic>.from(item),
      ];
    }
    return const [];
  }

  Map<String, dynamic>? get mapData {
    if (data is Map<String, dynamic>) return data as Map<String, dynamic>;
    if (data is Map) return Map<String, dynamic>.from(data as Map);
    return null;
  }
}

final class SessionExpiredException implements Exception {
  SessionExpiredException([this.message = 'Session expired. Please log in again.']);
  final String message;

  @override
  String toString() => message;
}
