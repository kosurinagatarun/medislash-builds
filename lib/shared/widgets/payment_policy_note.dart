import 'package:flutter/material.dart';

import 'package:medislashapk/core/theme/app_theme.dart';

enum PaymentPolicyVariant { appointment, appointmentZoomFull, diagnostics, diagnosticsVisit }

final class PaymentPolicyNote extends StatelessWidget {
  const PaymentPolicyNote({super.key, this.variant = PaymentPolicyVariant.appointment});

  final PaymentPolicyVariant variant;

  @override
  Widget build(BuildContext context) {
    final text = switch (variant) {
      PaymentPolicyVariant.appointment =>
        'Medislash collects a small online fee when you pay online. Other consultation or hospital charges are paid at the hospital when you visit.',
      PaymentPolicyVariant.appointmentZoomFull =>
        'Zoom Video Call is paid online in full (consultation fee + Medislash platform fee). Nothing is collected at the hospital — your video room opens before the slot.',
      PaymentPolicyVariant.diagnostics =>
        'Pay at lab / cash on collection: test charges are paid at the lab (or when the sample is collected) as the lab instructs. Pay online: you pay the full order total shown here (tests + platform fee) in checkout.',
      PaymentPolicyVariant.diagnosticsVisit =>
        'Medislash may collect only the diagnostics platform fee online when you choose that option — lab test charges are settled at the lab when you arrive (or as the lab instructs).',
    };

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.primaryTint,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(text, style: TextStyle(color: AppColors.textPrimary, fontSize: 12, height: 1.45)),
    );
  }
}
