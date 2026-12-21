import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/files/file_picker_service.dart';
import 'package:medislashapk/core/files/patient_upload.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/account/presentation/account_screens.dart';
import 'package:medislashapk/features/account/presentation/account_ui.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';

/// Add a report or photo to your own or a family member's records.
final class UploadFileScreen extends ConsumerStatefulWidget {
  const UploadFileScreen({super.key});

  @override
  ConsumerState<UploadFileScreen> createState() => _UploadFileScreenState();
}

final class _UploadFileScreenState extends ConsumerState<UploadFileScreen> {
  final _name = TextEditingController();
  PickedUploadFile? _file;
  Map<String, dynamic>? _member;
  bool _loading = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    try {
      final file = await pickPatientFile(context);
      if (file == null || !mounted) return;
      setState(() => _file = file);
      if (_name.text.trim().isEmpty) _name.text = file.name.replaceFirst(RegExp(r'\.[^.]+$'), '');
    } catch (e) {
      if (mounted) acToast(context, e.toString());
    }
  }

  Future<void> _upload() async {
    final file = _file;
    if (file == null) return acToast(context, 'Choose a file first');
    if (_name.text.trim().isEmpty) return acToast(context, 'Give the file a name');
    setState(() => _loading = true);
    try {
      await ref.read(patientUploadProvider)('patient/files', file, {
        'file_name': _name.text.trim(),
        if (_member != null) 'family_member_id': '${_member!['id']}',
      });
      ref.invalidate(filesProvider);
      if (!mounted) return;
      acToast(context, 'File uploaded');
      context.pop();
    } catch (e) {
      if (mounted) {
        acToast(context, e.toString());
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _pickMember(List<Map<String, dynamic>> members) async {
    final me = ref.read(authStateProvider).user?.displayName ?? 'Me';
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      backgroundColor: AppColors.listBackground,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, 16), children: [
          DsGroup(children: [
            for (final m in <Map<String, dynamic>?>[null, ...members])
              DsRow(
                title: m == null ? '$me (you)' : '${m['f_name'] ?? ''} ${m['l_name'] ?? ''}'.trim(),
                selected: _member?['id'] == m?['id'],
                onTap: () {
                  setState(() => _member = m);
                  Navigator.pop(ctx);
                },
              ),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(authStateProvider).isLoggedIn) return const AcLoginRequired(title: 'Upload file', redirect: RoutePaths.uploadFile);
    final members = ref.watch(familyMembersProvider).valueOrNull ?? const <Map<String, dynamic>>[];
    final me = ref.watch(authStateProvider).user?.displayName ?? 'Me';
    return DsScreen(
      title: 'Upload file',
      bottom: DsButton('Upload', loading: _loading, onPressed: _upload),
      children: [
        Semantics(
          button: true,
          child: InkWell(
            onTap: _loading ? null : _pick,
            borderRadius: BorderRadius.circular(22),
            child: CustomPaint(
              painter: _Dashes(AppColors.disabled.withValues(alpha: 0.6)),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 34),
                child: Column(children: [
                  Icon(_file == null ? Icons.photo_camera_outlined : Icons.check_circle_outline_rounded, size: 30, color: AppColors.primary),
                  const SizedBox(height: 10),
                  Text(_file?.name ?? 'Choose a photo or file', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textPrimary, fontSize: 14, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(_file == null ? 'PDF or image, up to 8 MB' : 'Tap to change', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                ]),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        DsGroup(children: [
          DsFieldRow('Name', controller: _name, hint: 'Report name', maxLength: 120),
          DsRow(title: 'For', value: _member == null ? me : '${_member!['f_name'] ?? ''} ${_member!['l_name'] ?? ''}'.trim(), onTap: () => _pickMember(members)),
        ]),
        const DsFootnote('Saved to your records. A hospital sees a file only when you attach it to a visit there.'),
      ],
    );
  }
}

final class _Dashes extends CustomPainter {
  const _Dashes(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(22)));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 11) {
        canvas.drawPath(metric.extractPath(d, d + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => old.color != color;
}
