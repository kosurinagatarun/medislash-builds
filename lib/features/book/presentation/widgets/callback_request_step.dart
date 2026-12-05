import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/config/app_config.dart';
import 'package:medislashapk/core/theme/app_theme.dart';

const _callbackNote =
    'Our team will contact you to arrange a meeting with the doctor. The doctor may be on emergency duty, on holiday, or otherwise unavailable — we will discuss timing with you and confirm the next steps.';

final class CallbackRequestStep extends ConsumerStatefulWidget {
  const CallbackRequestStep({
    super.key,
    required this.requestType,
    required this.doctorUserId,
    required this.clinicId,
    required this.doctorName,
    required this.clinicTitle,
    this.defaultName = '',
    this.defaultPhone = '',
    this.defaultEmail = '',
  });

  final String requestType;
  final String doctorUserId;
  final String clinicId;
  final String doctorName;
  final String clinicTitle;
  final String defaultName;
  final String defaultPhone;
  final String defaultEmail;

  @override
  ConsumerState<CallbackRequestStep> createState() => _CallbackRequestStepState();
}

final class _CallbackRequestStepState extends ConsumerState<CallbackRequestStep> {
  late final TextEditingController _name;
  late final TextEditingController _phone;
  bool _loading = false;
  String? _submittedId;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.defaultName);
    _phone = TextEditingController(text: widget.defaultPhone);
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  String get _typeLabel => widget.requestType == 'emergency' ? 'Emergency' : 'Video call';

  Future<void> _submit() async {
    if (_name.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter patient name')));
      return;
    }
    if (_phone.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter phone number')));
      return;
    }

    setState(() => _loading = true);
    try {
      final res = await ref.read(apiClientProvider).post(
            ApiEndpoints.addAppointmentCallbackRequest,
            auth: true,
            data: {
              'request_type': widget.requestType,
              'patient_name': _name.text.trim(),
              'phone': _phone.text.trim(),
              if (widget.defaultEmail.trim().isNotEmpty) 'email': widget.defaultEmail.trim(),
              'doctor_user_id': widget.doctorUserId,
              'clinic_id': widget.clinicId,
              'doctor_name': widget.doctorName,
              'clinic_title': widget.clinicTitle,
            },
          );
      if (!res.isSuccessful) {
        throw ApiException(res.message ?? 'Could not submit request');
      }
      final id = res.mapData?['id']?.toString() ?? (res.data is Map ? (res.data as Map)['id']?.toString() : null);
      if (mounted) setState(() => _submittedId = id);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _callSupport(String phone) async {
    final digits = phone.replaceAll(RegExp(r'[^\d+]'), '');
    if (digits.isEmpty) return;
    await launchUrl(Uri.parse('tel:$digits'));
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider).valueOrNull;
    final companyPhone = configValue(config, 'phone');

    if (_submittedId != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Request received', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text('Reference #$_submittedId', style: TextStyle(color: AppColors.textMuted)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.accentGreen.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Text(_callbackNote, style: const TextStyle(height: 1.4)),
          ),
          if (companyPhone.isNotEmpty) ...[
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => _callSupport(companyPhone),
              child: Text('Need help sooner? Call $companyPhone'),
            ),
          ],
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('$_typeLabel request', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.primaryBlue.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_callbackNote, style: const TextStyle(height: 1.4)),
              if (companyPhone.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('Or call Medislash directly at $companyPhone.'),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _name,
          decoration: const InputDecoration(labelText: 'Patient name'),
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _phone,
          decoration: const InputDecoration(labelText: 'Phone number'),
          keyboardType: TextInputType.phone,
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _loading ? null : _submit,
          child: _loading
              ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Submit request'),
        ),
      ],
    );
  }
}
