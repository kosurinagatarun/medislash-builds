import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_response.dart';
import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/network/connectivity_providers.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/auth/presentation/login_dialog.dart';
import 'package:medislashapk/features/book/data/appointment_booking_logic.dart';
import 'package:medislashapk/features/book/data/video_call_models.dart';
import 'package:medislashapk/features/book/data/video_session_service.dart';
import 'package:medislashapk/features/book/presentation/appointment_screens.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/shared/widgets/network_media_image.dart';

/// Checks the join window, then opens the Zoom web client in an in-app browser tab.
/// The browser asks for camera and microphone itself.
final class VideoPrecallScreen extends ConsumerStatefulWidget {
  const VideoPrecallScreen({super.key, required this.appointmentId});

  final String appointmentId;

  @override
  ConsumerState<VideoPrecallScreen> createState() => _VideoPrecallScreenState();
}

final class _VideoPrecallScreenState extends ConsumerState<VideoPrecallScreen> {
  /// Passcode of the call just opened, in case Zoom asks for it.
  String? _passcode;
  bool _opened = false;
  bool _loading = true;
  bool _joining = false;
  bool _retriedUnavailable = false;
  bool _wrongType = false;
  String? _error;
  Map<String, dynamic> _appointment = const {};
  String? _clientSessionId;
  VideoSessionService? _service;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
  }

  @override
  void dispose() {
    final sessionId = _clientSessionId;
    final service = _service;
    if (sessionId != null && sessionId.isNotEmpty && service != null) {
      unawaited(service.reportPresenceLeave(widget.appointmentId, sessionId));
    }
    super.dispose();
  }

  Future<void> _bootstrap() async {
    _service = ref.read(videoSessionServiceProvider);
    final ok = await ensureLoggedInDialog(
      context,
      ref,
      signupRedirect: RoutePaths.appointmentVideoCallPath(widget.appointmentId),
    );
    if (!mounted) return;
    if (!ok) {
      context.go(RoutePaths.appointmentDetailPath(widget.appointmentId));
      return;
    }
    await _refreshAppointment();
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _refreshAppointment() async {
    try {
      final appt =
          await ref.read(videoSessionServiceProvider).fetchAppointment(widget.appointmentId);
      if (!mounted) return;
      final type = appt['type']?.toString();
      setState(() {
        _appointment = appt;
        _wrongType = !isZoomType(type);
        _error = null;
      });
      ref.invalidate(appointmentDetailProvider(widget.appointmentId));
    } on SessionExpiredException {
      if (!mounted) return;
      final ok = await ensureLoggedInDialog(
        context,
        ref,
        signupRedirect: RoutePaths.appointmentVideoCallPath(widget.appointmentId),
      );
      if (ok && mounted) await _refreshAppointment();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  String get _patientName {
    final name = [
      _appointment['patient_f_name'],
      _appointment['patient_l_name'],
    ].where((e) => e != null && '$e'.trim().isNotEmpty).join(' ').trim();
    if (name.isNotEmpty) return name;
    return ref.read(authStateProvider).user?.displayName ?? 'Patient';
  }

  bool _canJoin(bool loggedIn) {
    if (!loggedIn) return false;
    if (_wrongType) return false;
    if (isAppointmentJoinHidden(_appointment['status']?.toString())) return false;
    final readiness = VideoCallReadiness.fromAppointment(_appointment);
    if (!readiness.canJoinNow) return false;
    if (_joining) return false;
    return true;
  }

  Future<void> _join() async {
    if (_joining) return;
    setState(() {
      _joining = true;
      _error = null;
    });
    try {
      await _joinOnce();
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  Future<void> _joinOnce() async {
    if (!ref.read(authStateProvider).isLoggedIn) {
      final ok = await ensureLoggedInDialog(
        context,
        ref,
        signupRedirect: RoutePaths.appointmentVideoCallPath(widget.appointmentId),
      );
      if (!ok || !mounted) return;
    }

    await _refreshAppointment();
    if (!mounted) return;

    if (_wrongType) {
      setState(() => _error = 'This appointment is not a Zoom Video Call.');
      return;
    }

    if (isAppointmentJoinHidden(_appointment['status']?.toString())) {
      _leaveToDetails();
      return;
    }

    final readiness = VideoCallReadiness.fromAppointment(_appointment);
    if (!readiness.canJoinNow) {
      setState(() => _error = _windowMessage(readiness));
      return;
    }

    final service = ref.read(videoSessionServiceProvider);
    _service = service;
    final clientSessionId = const Uuid().v4();
    _clientSessionId = clientSessionId;

    try {
      var session = await service.createSession(widget.appointmentId);
      if (session.isExpired) {
        session = await service.createSession(widget.appointmentId);
      }

      final url = session.browserUrl;
      final opened = url != null && await _openCall(url);
      if (!mounted) return;
      if (!opened) {
        _clientSessionId = null;
        setState(() => _error = 'Could not open the video room. Please try again.');
        return;
      }
      // "Left" is reported when the patient closes this screen.
      unawaited(service.reportPresenceJoin(widget.appointmentId, clientSessionId));
      setState(() {
        _opened = true;
        _passcode = session.passcode;
      });
    } on SessionExpiredException {
      _clientSessionId = null;
      if (!mounted) return;
      final ok = await ensureLoggedInDialog(
        context,
        ref,
        signupRedirect: RoutePaths.appointmentVideoCallPath(widget.appointmentId),
      );
      if (ok && mounted) await _joinOnce();
    } on ApiException catch (e) {
      _clientSessionId = null;
      if (!mounted) return;
      await _handleSessionError(e);
    } catch (_) {
      _clientSessionId = null;
      if (mounted) setState(() => _error = 'Could not join the video room.');
    }
  }

  Future<bool> _openCall(Uri url) async {
    try {
      if (await launchUrl(url, mode: LaunchMode.inAppBrowserView)) return true;
    } catch (_) {
      // No in-app tab on this phone: fall back to the browser.
    }
    try {
      return await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  String _windowMessage(VideoCallReadiness readiness) {
    final opens = readiness.joinOpensAt;
    if (opens != null) {
      return 'The call is not open yet. You can join from ${TimeOfDay.fromDateTime(opens.toLocal()).format(context)}.';
    }
    return 'The call is not open yet.';
  }

  Future<void> _handleSessionError(ApiException e) async {
    switch (e.statusCode) {
      case 401:
        final ok = await ensureLoggedInDialog(
          context,
          ref,
          signupRedirect: RoutePaths.appointmentVideoCallPath(widget.appointmentId),
        );
        if (ok && mounted) await _joinOnce();
        return;
      case 403:
        setState(() => _error = e.message.isNotEmpty
            ? e.message
            : 'You are not a participant in this consultation.');
        return;
      case 404:
        context.go(RoutePaths.appointments);
        return;
      case 409:
        await _refreshAppointment();
        if (isAppointmentJoinHidden(_appointment['status']?.toString())) {
          _leaveToDetails();
          return;
        }
        setState(() => _error = e.message);
        return;
      case 422:
        setState(() => _error = e.message.isNotEmpty
            ? e.message
            : 'This appointment is not a Zoom Video Call.');
        return;
      case 429:
        setState(() => _error =
            e.message.isNotEmpty ? e.message : 'Please wait a moment before joining again.');
        return;
      case 503:
        if (!_retriedUnavailable) {
          _retriedUnavailable = true;
          await _joinOnce();
          return;
        }
        setState(() => _error = 'Video calling is temporarily unavailable.');
        return;
      default:
        setState(() => _error = e.message);
    }
  }

  void _leaveToDetails() {
    if (!mounted) return;
    context.go(RoutePaths.appointmentDetailPath(widget.appointmentId));
  }

  @override
  Widget build(BuildContext context) {
    final loggedIn = ref.watch(authStateProvider).isLoggedIn;
    final readiness = VideoCallReadiness.fromAppointment(_appointment);
    final statusCopy = readiness.patientStatusCopy;
    final canJoin = _canJoin(loggedIn);
    final photo = _loading ? '' : visitPhoto(_appointment);
    final online = ref.watch(connectivityStreamProvider).maybeWhen(data: isOnline, orElse: () => true);

    if (_loading) return const DsScreen(title: 'Video consultation', body: LoadingView(message: 'Preparing your call…'));
    return DsScreen(
      title: 'Video consultation',
      onBack: _leaveToDetails,
      bottom: _wrongType
          ? DsButton('Back to appointment', onPressed: _leaveToDetails)
          : DsButton(_joining ? 'Opening…' : (_opened ? 'Rejoin call' : 'Join call'), kind: DsButtonKind.success, loading: _joining, onPressed: canJoin ? _join : null),
      children: [
        Container(
          height: 300,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [AppColors.primaryTint, AppColors.secondaryTint]),
          ),
          alignment: Alignment.bottomCenter,
          child: SizedBox(width: 230, height: 276, child: NetworkMediaImage(url: photo, fit: BoxFit.cover, alignment: Alignment.topCenter, placeholderIcon: Icons.videocam_outlined, backgroundColor: Colors.transparent)),
        ),
        const SizedBox(height: 10),
        if (_wrongType)
          const DsFootnote('This appointment is not a Zoom Video Call.')
        else ...[
          DsListRow(
            icon: Icons.wifi_rounded,
            title: 'Connection',
            subtitle: online ? 'Connected' : 'No internet',
            trailing: DsTag(online ? 'Online' : 'Offline', tone: online ? DsTone.green : DsTone.danger),
          ),
          if (statusCopy != null && !readiness.canJoinNow) DsFootnote(statusCopy),
          if (_opened) DsFootnote((_passcode ?? '').isEmpty ? 'Your call opened in the browser.' : 'Your call opened in the browser. If Zoom asks for a passcode, enter $_passcode'),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_error!, style: TextStyle(color: AppColors.error, fontSize: 13, height: 1.4))),
          if (_error != null && (readiness.isFailed || _retriedUnavailable)) TextButton(onPressed: () => context.push(RoutePaths.contactUs), child: const Text('Contact support')),
          const DsLabel('Before you join'),
          const DsChecklist(['Allow camera and microphone when the browser asks', 'Sit in a quiet, well-lit place', 'Keep earlier reports near you', 'Use Wi-Fi if mobile signal is weak']),
          if (_appointment.isNotEmpty) ...[
            const DsLabel('This call'),
            DsSummary([
              ('Date', '${visitDay(_appointment)} · ${visitClock(_appointment)}'),
              ('Doctor', visitDoctor(_appointment)),
              if (_patientName.isNotEmpty) ('Patient', _patientName),
            ]),
          ],
        ],
      ],
    );
  }
}
