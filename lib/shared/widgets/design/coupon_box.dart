import 'package:flutter/material.dart';

import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';

/// "Have a coupon?" box for a checkout: type a code, [check] asks the server, the page shows the saving.
/// [T] is whatever the page keeps for an accepted coupon; [appliedText] describes it once applied.
final class CouponBox<T> extends StatefulWidget {
  const CouponBox({super.key, required this.appliedText, required this.check, required this.onChanged, this.enabled = true});

  /// Null while no coupon is applied.
  final String? appliedText;
  final Future<({T? value, String message})> Function(String code) check;
  final ValueChanged<T?> onChanged;
  final bool enabled;

  @override
  State<CouponBox<T>> createState() => _CouponBoxState<T>();
}

final class _CouponBoxState<T> extends State<CouponBox<T>> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    final code = _code.text.trim();
    if (code.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await widget.check(code);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = r.value == null ? r.message : null;
    });
    if (r.value != null) {
      _code.clear();
      widget.onChanged(r.value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final applied = widget.appliedText;
    if (applied != null) {
      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
        decoration: BoxDecoration(color: AppColors.success.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Icon(Icons.local_offer_outlined, size: 19, color: AppColors.success),
          const SizedBox(width: 10),
          Expanded(child: Text(applied, style: TextStyle(color: AppColors.success, fontSize: 13.5, fontWeight: FontWeight.w700))),
          TextButton(onPressed: widget.enabled ? () => widget.onChanged(null) : null, child: const Text('Remove')),
        ]),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: TextField(
              controller: _code,
              enabled: widget.enabled && !_busy,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.done,
              autocorrect: false,
              enableSuggestions: false,
              onSubmitted: (_) => _apply(),
              onChanged: (_) => setState(() => _error = null),
              decoration: dsInput(hint: 'Coupon code', icon: Icons.local_offer_outlined),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            height: 50,
            child: FilledButton(
              onPressed: widget.enabled && !_busy && _code.text.trim().isNotEmpty ? _apply : null,
              child: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Apply'),
            ),
          ),
        ]),
        if (_error != null) Padding(padding: const EdgeInsets.fromLTRB(6, 6, 0, 0), child: Text(_error!, style: TextStyle(color: AppColors.error, fontSize: 12.5))),
      ]),
    );
  }
}
