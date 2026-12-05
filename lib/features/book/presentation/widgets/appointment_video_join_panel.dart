import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/book/data/appointment_booking_logic.dart';
import 'package:medislashapk/features/book/data/video_call_models.dart';

/// Website `ZoomJoinPanel` parity: status copy + navigate to pre-check only.
/// Manual Video Consultant opens `meeting_link` externally (never video-session).
final class AppointmentVideoJoinPanel extends StatefulWidget {
  const AppointmentVideoJoinPanel({
    super.key,
    required this.appointmentId,
    required this.appointment,
    this.pollReadiness = false,
    this.onRefreshAppointment,
  });

  final String appointmentId;
  final Map<String, dynamic> appointment;
  final bool pollReadiness;
  final VoidCallback? onRefreshAppointment;

  @override
  State<AppointmentVideoJoinPanel> createState() => _AppointmentVideoJoinPanelState();
}

final class _AppointmentVideoJoinPanelState extends State<AppointmentVideoJoinPanel> {
  Timer? _poll;
  int _polls = 0;

  @override
  void initState() {
    super.initState();
    if (widget.pollReadiness) {
      _maybeStartPoll(widget.appointment);
    }
  }

  @override
  void didUpdateWidget(covariant AppointmentVideoJoinPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.pollReadiness) {
      _maybeStartPoll(widget.appointment);
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  void _maybeStartPoll(Map<String, dynamic> appt) {
    final type = appt['type']?.toString();
    final readiness = VideoCallReadiness.fromAppointment(appt);
    final shouldPoll = isZoomType(type) &&
        !isAppointmentJoinHidden(appt['status']?.toString()) &&
        !readiness.canJoinNow &&
        (readiness.isPending || (readiness.isReady && !readiness.canJoinNow));
    if (!shouldPoll) {
      _poll?.cancel();
      _poll = null;
      return;
    }
    if (_poll != null) return;
    _poll = Timer.periodic(const Duration(seconds: 8), (timer) {
      _polls += 1;
      if (!mounted || _polls >= 6) {
        timer.cancel();
        _poll = null;
        return;
      }
      widget.onRefreshAppointment?.call();
    });
  }

  Future<void> _openManualLink(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final appt = widget.appointment;
    final type = appt['type']?.toString();
    final status = appt['status']?.toString();

    if (!isVideoType(type)) return const SizedBox.shrink();

    if (isAppointmentJoinHidden(status)) {
      return Padding(
        padding: EdgeInsets.only(top: 16),
        child: Text(
          'This appointment is no longer active.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textMuted, fontSize: 13.5, height: 1.4),
        ),
      );
    }

    final meetingLink = appt['meeting_link']?.toString().trim() ?? '';
    final readiness = VideoCallReadiness.fromAppointment(appt);

    // Manual Video Consultant — external meeting_link only. Never video-session.
    if (!isZoomType(type) && !readiness.isZoom) {
      if (meetingLink.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: FilledButton.icon(
          onPressed: () => _openManualLink(meetingLink),
          icon: const Icon(Icons.videocam_outlined),
          label: const Text('Join Meeting'),
        ),
      );
    }

    // Zoom Video Call — CTA opens pre-check only (never starts SDK / browser here).
    final copy = readiness.patientStatusCopy;
    final canJoin = readiness.isZoom && readiness.canJoinNow && readiness.isReady;

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (copy != null) ...[
            Text(
              copy,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textMuted, fontSize: 13.5, height: 1.4),
            ),
            if (readiness.isReady && !readiness.canJoinNow && readiness.joinOpensAt != null) ...[
              const SizedBox(height: 6),
              Text(
                'Join opens at ${DateFormat('h:mm a').format(readiness.joinOpensAt!.toLocal())}.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textMuted, fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ],
            const SizedBox(height: 10),
          ],
          if (readiness.isFailed)
            OutlinedButton(
              onPressed: () => context.push(RoutePaths.contactUs),
              child: const Text('Contact support'),
            ),
          if (canJoin)
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF15803D)),
              onPressed: () => context.push(RoutePaths.appointmentVideoCallPath(widget.appointmentId)),
              icon: const Icon(Icons.videocam_outlined),
              label: const Text('Join video consultation'),
            ),
        ],
      ),
    );
  }
}
