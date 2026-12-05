import 'package:medislashapk/features/book/data/appointment_booking_logic.dart';

/// Readiness from `GET get_appointment/{id}` → `data.video_call`.
/// Join window is server-owned (`can_join_now`); do not recompute on the client.
final class VideoCallReadiness {
  const VideoCallReadiness({
    required this.isZoom,
    this.status,
    this.joinOpensAt,
    this.joinClosesAt,
    required this.canJoinNow,
    this.durationMinutes,
    this.presenceEvents = const [],
  });

  final bool isZoom;
  final String? status; // pending|ready|failed|cancelled|ended
  final DateTime? joinOpensAt;
  final DateTime? joinClosesAt;
  final bool canJoinNow;
  final int? durationMinutes;
  final List<VideoPresenceEvent> presenceEvents;

  String get normalizedStatus => (status ?? '').trim().toLowerCase();

  bool get isPending => normalizedStatus == 'pending';
  bool get isReady => normalizedStatus == 'ready';
  bool get isFailed => normalizedStatus == 'failed';
  bool get isCancelled => normalizedStatus == 'cancelled';
  bool get isEnded => normalizedStatus == 'ended';

  /// Website `ZoomJoinPanel` patient copy.
  String? get patientStatusCopy {
    if (isPending) {
      return 'We are setting up your video room. This usually takes a few seconds.';
    }
    if (isReady && !canJoinNow) {
      return 'Your video room is ready. The join button opens shortly before your slot.';
    }
    if (isFailed) {
      return 'We could not set up your video room. Our team has been notified and will contact you.';
    }
    if (isEnded) return 'This consultation has ended.';
    if (isCancelled) return 'This video room was cancelled.';
    return null;
  }

  factory VideoCallReadiness.fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      return const VideoCallReadiness(isZoom: false, canJoinNow: false);
    }
    final events = <VideoPresenceEvent>[];
    final rawEvents = json['presence_events'];
    if (rawEvents is List) {
      for (final item in rawEvents) {
        if (item is Map) {
          events.add(VideoPresenceEvent.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    return VideoCallReadiness(
      isZoom: json['is_zoom'] == true,
      status: json['status']?.toString(),
      joinOpensAt: _parseDateTime(json['join_opens_at']),
      joinClosesAt: _parseDateTime(json['join_closes_at']),
      canJoinNow: json['can_join_now'] == true,
      durationMinutes: _asIntOrNull(json['duration_minutes']),
      presenceEvents: events,
    );
  }

  factory VideoCallReadiness.fromAppointment(Map<String, dynamic> appointment) {
    final raw = appointment['video_call'];
    if (raw is Map) {
      return VideoCallReadiness.fromJson(Map<String, dynamic>.from(raw));
    }
    if (isZoomType(appointment['type']?.toString())) {
      return const VideoCallReadiness(isZoom: true, status: 'pending', canJoinNow: false);
    }
    return const VideoCallReadiness(isZoom: false, canJoinNow: false);
  }
}

final class VideoPresenceEvent {
  const VideoPresenceEvent({
    this.id,
    this.appointmentId,
    this.userId,
    this.participantRole,
    this.participantName,
    this.action,
    this.occurredAt,
    this.clientSessionId,
    this.source,
  });

  final int? id;
  final int? appointmentId;
  final int? userId;
  final String? participantRole; // doctor|patient|staff
  final String? participantName;
  final String? action; // joined|left
  final DateTime? occurredAt;
  final String? clientSessionId;
  final String? source;

  factory VideoPresenceEvent.fromJson(Map<String, dynamic> json) {
    return VideoPresenceEvent(
      id: _asIntOrNull(json['id']),
      appointmentId: _asIntOrNull(json['appointment_id']),
      userId: _asIntOrNull(json['user_id']),
      participantRole: json['participant_role']?.toString(),
      participantName: json['participant_name']?.toString(),
      action: json['action']?.toString(),
      occurredAt: _parseDateTime(json['occurred_at']),
      clientSessionId: json['client_session_id']?.toString(),
      source: json['source']?.toString(),
    );
  }
}

/// Join package from `POST /appointments/{id}/video-session`.
/// The app opens [browserUrl] in an in-app browser tab.
final class VideoSession {
  const VideoSession({
    required this.version,
    required this.provider,
    required this.appointmentId,
    required this.meetingNumber,
    required this.passcode,
    required this.signature,
    required this.sdkKey,
    required this.role,
    required this.expiresAtEpochSec,
    required this.userName,
    this.zak,
    this.durationMinutes,
    this.joinClosesAt,
    this.webJoinUrl,
    this.joinUrl,
  });

  final int version;
  final String provider;
  final int appointmentId;
  final String meetingNumber;
  final String passcode;
  final String signature;
  final String sdkKey;
  final int role; // 0 participant, 1 host — from server only
  final int expiresAtEpochSec;
  final String userName;
  final String? zak;
  final int? durationMinutes;
  final DateTime? joinClosesAt;
  final String? webJoinUrl; // Zoom web client
  final String? joinUrl; // ordinary meeting link

  bool get isHost => role == 1;

  /// The Zoom web client page, or the ordinary meeting link when there is none.
  /// Only secure Zoom addresses are opened.
  Uri? get browserUrl {
    for (final raw in [webJoinUrl, joinUrl]) {
      final uri = Uri.tryParse(raw?.trim() ?? '');
      if (uri == null || uri.scheme != 'https') continue;
      if (uri.host == 'zoom.us' || uri.host.endsWith('.zoom.us')) return uri;
    }
    return null;
  }

  /// 30s buffer before [expiresAtEpochSec] — refetch session before join.
  bool get isExpired =>
      DateTime.now().millisecondsSinceEpoch ~/ 1000 >= expiresAtEpochSec - 30;

  factory VideoSession.fromJson(Map<String, dynamic> json) {
    return VideoSession(
      version: _asInt(json['version'], 1),
      provider: json['provider']?.toString() ?? '',
      appointmentId: _asInt(json['appointment_id']),
      meetingNumber: json['meeting_number']?.toString() ?? '',
      passcode: json['passcode']?.toString() ?? '',
      signature: json['signature']?.toString() ?? '',
      sdkKey: json['sdk_key']?.toString() ?? '',
      role: _asInt(json['role']),
      expiresAtEpochSec: _parseExpiresAtEpoch(json['expires_at']),
      userName: json['user_name']?.toString() ?? 'Patient',
      zak: json['zak']?.toString(),
      durationMinutes: _asIntOrNull(json['duration_minutes']),
      joinClosesAt: _parseDateTime(json['join_closes_at']),
      webJoinUrl: json['web_join_url']?.toString(),
      joinUrl: json['join_url']?.toString(),
    );
  }
}

DateTime? _parseDateTime(dynamic value) {
  if (value == null) return null;
  return DateTime.tryParse(value.toString());
}

/// API may send unix seconds or an ISO-8601 string.
int _parseExpiresAtEpoch(dynamic value) {
  if (value is num) return value.toInt();
  final asInt = int.tryParse('$value');
  if (asInt != null) return asInt;
  final dt = DateTime.tryParse('$value');
  if (dt != null) return dt.millisecondsSinceEpoch ~/ 1000;
  return 0;
}

int _asInt(dynamic value, [int fallback = 0]) {
  if (value is num) return value.toInt();
  return int.tryParse('$value') ?? fallback;
}

int? _asIntOrNull(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toInt();
  return int.tryParse('$value');
}
