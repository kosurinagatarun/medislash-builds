import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:medislashapk/core/api/api_response.dart';
import 'package:medislashapk/core/auth/auth_providers.dart';

const String kApiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'https://api.medislash.in/api/v1',
);

/// Dio URI-joins relative paths against [baseUrl]. Without a trailing slash,
/// `.../api/v1` + `get_doctor` becomes `.../api/get_doctor` (drops `v1`) and
/// the server returns the website HTML page instead of JSON.
String normalizeApiBaseUrl(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return 'https://api.medislash.in/api/v1/';
  return trimmed.endsWith('/') ? trimmed : '$trimmed/';
}

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(ref);
});

final class ApiClient {
  ApiClient(this._ref)
      : _dio = Dio(
          BaseOptions(
            baseUrl: normalizeApiBaseUrl(kApiBaseUrl),
            connectTimeout: const Duration(seconds: 30),
            receiveTimeout: const Duration(seconds: 60),
            headers: const {
              'Accept': 'application/json',
              'User-Agent':
                  'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 '
                  '(KHTML, like Gecko) Chrome/122.0.0.0 Mobile Safari/537.36',
            },
            responseType: ResponseType.plain,
            validateStatus: (status) => status != null && status < 500,
          ),
        );

  final Ref _ref;
  final Dio _dio;

  Future<ApiResponse> get(
    String endpoint, {
    Map<String, dynamic>? query,
    bool auth = false,
  }) async {
    final options = await _options(auth: auth);
    return _request(
      () => _dio.get(
        endpoint,
        queryParameters: query,
        options: options,
      ),
      auth: auth,
      debugLabel: endpoint,
    );
  }

  Future<ApiResponse> post(
    String endpoint, {
    Map<String, dynamic>? data,
    bool auth = true,
    bool json = true,
  }) async {
    final options = await _options(auth: auth, json: json);
    return _request(
      () => _dio.post(
        endpoint,
        data: data,
        options: options,
      ),
      auth: auth,
      debugLabel: endpoint,
    );
  }

  Future<ApiResponse> put(
    String endpoint, {
    Map<String, dynamic>? data,
    bool auth = true,
  }) async {
    final options = await _options(auth: auth);
    return _request(
      () => _dio.put(
        endpoint,
        data: data,
        options: options,
      ),
      auth: auth,
      debugLabel: endpoint,
    );
  }

  Future<ApiResponse> delete(
    String endpoint, {
    Map<String, dynamic>? data,
    bool auth = true,
  }) async {
    final options = await _options(auth: auth);
    return _request(
      () => _dio.delete(
        endpoint,
        data: data,
        options: options,
      ),
      auth: auth,
      debugLabel: endpoint,
    );
  }

  /// Multipart upload mirroring website `UPLOAD` / FormData POSTs.
  Future<ApiResponse> postMultipart(
    String endpoint, {
    required Map<String, dynamic> fields,
    Map<String, MultipartFile> files = const {},
    bool auth = true,
  }) async {
    final formData = FormData.fromMap({...fields, ...files});
    return postFormData(endpoint, formData: formData, auth: auth);
  }

  Future<ApiResponse> postFormData(
    String endpoint, {
    required FormData formData,
    bool auth = true,
  }) async {
    final options = await _options(auth: auth, json: false);
    return _request(
      () => _dio.post(
        endpoint,
        data: formData,
        options: options.copyWith(
          sendTimeout: const Duration(seconds: 120),
          receiveTimeout: const Duration(seconds: 120),
        ),
      ),
      auth: auth,
      debugLabel: endpoint,
    );
  }

  /// Ends a session on the server. Best effort, and never counted as "session expired".
  Future<void> revokeToken(String token) async {
    try {
      await _dio.post<dynamic>(
        'logout',
        // The website stays signed in, so it keeps its own notifications.
        data: {'keep_web_push': 1},
        options: Options(
          headers: {'Accept': 'application/json', 'Authorization': 'Bearer $token', 'X-Api-Token': token},
          sendTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 8),
        ),
      );
    } catch (_) {
      // Offline: the phone is signed out all the same.
    }
  }

  static MultipartFile filePart(String path, {String? filename}) {
    final name = filename ?? path.split(RegExp(r'[/\\]')).last;
    return MultipartFile.fromFileSync(path, filename: name);
  }

  Future<Options> _options({required bool auth, bool json = true}) async {
    final headers = <String, dynamic>{'Accept': 'application/json'};
    if (json) headers['Content-Type'] = 'application/json';
    if (auth) {
      final token = _ref.read(authStateProvider).user?.token;
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
        headers['X-Api-Token'] = token;
      }
    }
    return Options(headers: headers);
  }

  Future<ApiResponse> _request(
    Future<Response<dynamic>> Function() call, {
    required bool auth,
    String? debugLabel,
  }) async {
    try {
      final response = await call();
      final body = await _normalizeJsonMap(response.data, debugLabel: debugLabel);
      final api = ApiResponse.fromJson(body);
      if (auth && _isSessionExpired(response.statusCode, body)) {
        _ref.read(authStateProvider.notifier).markSessionExpired();
        throw SessionExpiredException(
          api.message ?? 'Session expired. Please log in again.',
        );
      }
      return api;
    } on ApiException {
      rethrow;
    } on SessionExpiredException {
      rethrow;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      final body = e.response?.data;
      if (auth && _isSessionExpired(status, body)) {
        _ref.read(authStateProvider.notifier).markSessionExpired();
        throw SessionExpiredException(
          _messageFromBody(body) ?? 'Session expired. Please log in again.',
        );
      }
      if (kDebugMode && debugLabel != null) {
        debugPrint(
          'API $debugLabel failed: ${e.type} ${e.message} '
          '${redactSensitiveForLog(_mapFromBody(body))}',
        );
      }
      throw ApiException(
        _dioErrorMessage(e, body),
        statusCode: status,
        data: _envelopeData(body),
      );
    } catch (e) {
      if (kDebugMode && debugLabel != null) {
        debugPrint('API $debugLabel parse error: $e');
      }
      throw ApiException('Could not read server response.');
    }
  }

  /// Large catalog payloads (e.g. ~3MB doctors list) decode off the UI isolate.
  static const int _isolateJsonThreshold = 180000;

  Future<Map<String, dynamic>> _normalizeJsonMap(dynamic raw, {String? debugLabel}) async {
    if (raw == null) return {};
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    if (raw is String && raw.trim().isNotEmpty) {
      final trimmed = raw.trimLeft();
      if (trimmed.startsWith('<!') || trimmed.toLowerCase().startsWith('<html')) {
        if (kDebugMode) {
          debugPrint(
            'API ${debugLabel ?? 'request'} got HTML instead of JSON '
            '(first 80 chars): ${trimmed.substring(0, trimmed.length.clamp(0, 80))}',
          );
        }
        throw ApiException(
          'Server returned a web page instead of API data. Please retry.',
        );
      }
      final decoded = trimmed.length >= _isolateJsonThreshold
          ? await compute(_decodeJsonObject, trimmed)
          : jsonDecode(trimmed);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    }
    return {};
  }

  String _dioErrorMessage(DioException e, dynamic body) {
    final fromBody = _messageFromBody(body);
    if (fromBody != null && fromBody.isNotEmpty) return fromBody;
    return switch (e.type) {
      DioExceptionType.connectionTimeout || DioExceptionType.receiveTimeout => 'Connection timed out. Check your internet.',
      DioExceptionType.connectionError => 'No internet connection.',
      DioExceptionType.badCertificate => 'Secure connection failed.',
      _ => e.message ?? 'Something went wrong.',
    };
  }

  bool _isSessionExpired(int? status, dynamic body) {
    if (status == 401) return true;
    if (body is Map) {
      if (body['response'] == 401) return true;
      if (body['sessionExpired'] == true) return true;
      if (body['status'] == false) {
        final msg = body['message']?.toString().toLowerCase() ?? '';
        if (msg.contains('authenticated') ||
            msg.contains('login') ||
            msg.contains('unauthorized')) {
          return true;
        }
      }
    }
    return false;
  }

  String? _messageFromBody(dynamic body) {
    final map = _mapFromBody(body);
    if (map != null && map['message'] != null) {
      return map['message'].toString();
    }
    return null;
  }

  Map<String, dynamic>? _mapFromBody(dynamic body) {
    if (body is Map<String, dynamic>) return body;
    if (body is Map) return Map<String, dynamic>.from(body);
    if (body is String && body.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(body);
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    return null;
  }

  Map<String, dynamic>? _envelopeData(dynamic body) {
    final map = _mapFromBody(body);
    if (map == null) return null;
    final inner = map['data'];
    if (inner is Map) return Map<String, dynamic>.from(inner);
    return map;
  }
}

const _sensitiveLogKeys = {
  'signature',
  'passcode',
  'zak',
  'password',
  'jwt',
  'jwttoken',
  'token',
};

/// Top-level for [compute] — keep large catalog JSON off the UI thread.
Object? _decodeJsonObject(String raw) => jsonDecode(raw);

/// Redacts Zoom session secrets before any debug print. Never persist those fields.
Object? redactSensitiveForLog(Object? value) {
  if (value is Map) {
    return {
      for (final entry in value.entries)
        entry.key: _sensitiveLogKeys.contains(entry.key.toString().toLowerCase())
            ? '***'
            : redactSensitiveForLog(entry.value),
    };
  }
  if (value is List) {
    return [for (final item in value) redactSensitiveForLog(item)];
  }
  return value;
}

final class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.data});
  final String message;
  final int? statusCode;
  final Map<String, dynamic>? data;

  @override
  String toString() => message;
}

/// The gateway may have taken the money, but the app could not get the payment number.
final class PaymentUnconfirmedException extends ApiException {
  PaymentUnconfirmedException(this.cfOrderId)
      : super('We could not confirm your payment yet. If money was deducted, check your bookings in a few minutes before paying again.');

  final String cfOrderId;
}
