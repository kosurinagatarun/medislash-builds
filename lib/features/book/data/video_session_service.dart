import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/api/api_response.dart';
import 'package:medislashapk/features/book/data/video_call_models.dart';

final videoSessionServiceProvider = Provider<VideoSessionService>((ref) {
  return VideoSessionService(ref.read(apiClientProvider));
});

final class VideoSessionService {
  VideoSessionService(this._client);

  final ApiClient _client;

  Future<Map<String, dynamic>> fetchAppointment(String appointmentId) async {
    final res = await _client.get(
      '${ApiEndpoints.getAppointment}/$appointmentId',
      auth: true,
    );
    if (!res.isSuccessful) {
      throw ApiException(
        res.message ?? 'Could not load appointment.',
        statusCode: _statusOf(res),
        data: res.mapData,
      );
    }
    return res.mapData ?? {};
  }

  /// POST empty body immediately before Meeting SDK join. Never persist secrets.
  Future<VideoSession> createSession(String appointmentId) async {
    final res = await _client.post(
      ApiEndpoints.appointmentVideoSession(appointmentId),
      data: const <String, dynamic>{},
      auth: true,
    );
    if (!res.isSuccessful) {
      throw ApiException(
        res.message ?? 'Could not start video session.',
        statusCode: _statusOf(res),
        data: res.mapData,
      );
    }
    final data = res.mapData;
    if (data == null) {
      throw ApiException(res.message ?? 'The video room is not ready yet.');
    }
    final session = VideoSession.fromJson(data);
    if (session.provider != 'zoom' ||
        session.signature.isEmpty ||
        session.meetingNumber.isEmpty ||
        session.sdkKey.isEmpty) {
      throw ApiException(res.message ?? 'The video room is not ready yet.');
    }
    return session;
  }

  /// Best-effort presence ping. Failure must not block the call.
  Future<void> reportPresenceJoin(String appointmentId, String clientSessionId) async {
    try {
      await _client.post(
        ApiEndpoints.appointmentVideoPresenceJoin(appointmentId),
        data: {'client_session_id': clientSessionId},
        auth: true,
      );
    } catch (_) {}
  }

  /// Best-effort leave when SDK ends / user leaves / screen disposed.
  Future<void> reportPresenceLeave(String appointmentId, String clientSessionId) async {
    try {
      await _client.post(
        ApiEndpoints.appointmentVideoPresenceLeave(appointmentId),
        data: {'client_session_id': clientSessionId},
        auth: true,
      );
    } catch (_) {}
  }

  int? _statusOf(ApiResponse res) {
    final raw = res.response;
    if (raw is num) return raw.toInt();
    return int.tryParse('$raw');
  }
}
