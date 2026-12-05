import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:medislashapk/core/theme/app_theme.dart';

final class OnCallBookingSection extends StatelessWidget {
  const OnCallBookingSection({
    super.key,
    required this.clinicName,
    required this.companyPhone,
    required this.onContinue,
  });

  final String clinicName;
  final String companyPhone;
  final VoidCallback onContinue;

  Future<void> _call(BuildContext context) async {
    final digits = companyPhone.replaceAll(RegExp(r'[^\d+]'), '');
    if (digits.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Clinic phone number is not available')),
      );
      return;
    }
    final uri = Uri.parse('tel:$digits');
    if (!await launchUrl(uri)) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open phone dialer')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.primaryBlue.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.phone_in_talk, color: AppColors.primaryBlue),
                  SizedBox(width: 8),
                  Text('On call — book by phone', style: TextStyle(fontWeight: FontWeight.w800)),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'This doctor does not use online time slots. Call ${clinicName.isNotEmpty ? clinicName : 'the clinic'}'
                '${companyPhone.isNotEmpty ? ' at $companyPhone' : ''} to schedule your visit.',
                style: TextStyle(color: AppColors.textMuted, height: 1.4),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (companyPhone.isNotEmpty)
          OutlinedButton.icon(
            onPressed: () => _call(context),
            icon: const Icon(Icons.call),
            label: Text('Call to book ($companyPhone)'),
          ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: onContinue,
          child: const Text('Continue to patient details'),
        ),
      ],
    );
  }
}
