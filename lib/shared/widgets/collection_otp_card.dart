import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:medislashapk/core/theme/app_theme.dart';

/// Collection OTP card matching website DiagnosticOrderDetails.
final class CollectionOtpCard extends StatefulWidget {
  const CollectionOtpCard({
    super.key,
    required this.otp,
    this.title = 'COLLECTION OTP',
    this.subtitle = 'Show this at the lab',
  });

  final String otp;
  final String title;
  final String subtitle;

  @override
  State<CollectionOtpCard> createState() => _CollectionOtpCardState();
}

final class _CollectionOtpCardState extends State<CollectionOtpCard> {
  bool _revealed = false;
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.otp));
    if (!mounted) return;
    setState(() => _copied = true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('OTP copied'), duration: Duration(seconds: 2)),
    );
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  void _toggle() {
    final next = !_revealed;
    setState(() => _revealed = next);
    if (next) _copy();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: AppColors.border,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.primary, width: 1.5),
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.tone(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Icon(Icons.science_outlined, color: AppColors.primaryBlue),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title.toUpperCase(),
                        style: TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                          letterSpacing: 0.4,
                        ),
                      ),
                      Text(
                        widget.subtitle,
                        style: TextStyle(color: AppColors.textMuted, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
              decoration: BoxDecoration(
                color: _revealed ? AppColors.tone(0xFFEFF6FF) : AppColors.tone(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _revealed ? AppColors.tone(0xFFBFDBFE) : AppColors.tone(0xFFCBD5E1),
                  width: 2,
                ),
              ),
              child: Text(
                _revealed ? widget.otp : '••••••',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _revealed ? AppColors.primary : const Color(0xFF94A3B8),
                  fontWeight: FontWeight.w900,
                  fontSize: _revealed ? 32 : 28,
                  letterSpacing: _revealed ? 8 : 6,
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (_revealed)
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _copy,
                      icon: Icon(_copied ? Icons.check : Icons.copy, size: 18),
                      label: Text(_copied ? 'Copied!' : 'Copy OTP'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _toggle,
                    icon: const Icon(Icons.visibility_off, size: 18),
                    label: const Text('Hide'),
                  ),
                ],
              )
            else
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _toggle,
                  icon: const Icon(Icons.visibility, size: 18),
                  label: const Text('Reveal OTP'),
                ),
              ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.tone(0xFFFFF7ED),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(Icons.warning_amber_rounded, size: 18, color: Color(0xFFC2410C)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Keep this OTP safe. Required for sample collection.',
                      style: TextStyle(color: AppColors.inkTone(0xFF9A3412), fontSize: 12, fontWeight: FontWeight.w600, height: 1.3),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
