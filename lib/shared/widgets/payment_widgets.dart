import 'package:flutter/material.dart';

import 'package:medislashapk/core/payments/payment_service.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';

final class PaymentGatewayPicker extends StatelessWidget {
  const PaymentGatewayPicker({
    super.key,
    required this.gateways,
    required this.selected,
    required this.onChanged,
    this.enabled = true,
  });

  final List<Map<String, dynamic>> gateways;
  final String? selected;
  final ValueChanged<String?> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (gateways.isEmpty) {
      return Text(
        'No online payment gateway is active. Contact support or choose pay-at-venue if available.',
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
      );
    }

    final effectiveSelected = selected ?? preferredPaymentGatewayKey(gateways);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const DsLabel('Pay with', top: 4),
        DsGroup(
          children: [
            for (final gateway in gateways)
              Builder(builder: (context) {
                final key = paymentGatewayKey(gateway);
                final isSelected = effectiveSelected == key || (key == 'cashfree' && (effectiveSelected.contains('cashfree')));
                return DsRow(
                  icon: Icons.credit_card_rounded,
                  title: gateway['title']?.toString() ?? 'Cashfree',
                  subtitle: 'UPI, cards, net banking, wallets',
                  selected: isSelected,
                  onTap: enabled ? () => onChanged(key) : null,
                );
              }),
          ],
        ),
      ],
    );
  }
}

final class PaymentSummaryCard extends StatelessWidget {
  const PaymentSummaryCard({
    super.key,
    required this.lines,
    required this.totalLabel,
    required this.totalAmount,
  });

  final List<(String label, String value)> lines;
  final String totalLabel;
  final double totalAmount;

  @override
  Widget build(BuildContext context) {
    return DsSummary(
      lines,
      totalLabel: totalLabel,
      total: '₹${totalAmount.toStringAsFixed(totalAmount % 1 == 0 ? 0 : 2)}',
    );
  }
}
