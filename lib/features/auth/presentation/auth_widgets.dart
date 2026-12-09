import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:medislashapk/core/theme/app_theme.dart';

/// Seconds before a new code may be asked for.
const kOtpResendSeconds = 60;

/// The resend countdown shared by the login page, sign up and the login dialog.
mixin OtpCountdown<T extends StatefulWidget> on State<T> {
  int resendIn = kOtpResendSeconds;
  Timer? _countdown;

  void startCountdown() {
    _countdown?.cancel();
    setState(() => resendIn = kOtpResendSeconds);
    _countdown = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (resendIn <= 1) {
        timer.cancel();
        setState(() => resendIn = 0);
      } else {
        setState(() => resendIn -= 1);
      }
    });
  }

  @override
  void dispose() {
    _countdown?.cancel();
    super.dispose();
  }
}

void authToast(BuildContext context, String message, {bool success = false}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), backgroundColor: success ? AppColors.successButton : null),
  );
}

/// Large left-aligned heading with a muted line under it.
final class StartHeading extends StatelessWidget {
  const StartHeading(this.title, this.line, {super.key});

  final String title;
  final String line;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 35),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(header: true, child: Text(title, style: TextStyle(color: AppColors.textPrimary, fontSize: 30, height: 1.15, fontWeight: FontWeight.w700, letterSpacing: -0.6))),
            const SizedBox(height: 7),
            Text(line, style: TextStyle(color: AppColors.textMuted, fontSize: 14.5, height: 1.5)),
          ],
        ),
      );
}

InputDecoration _filled({String? hint, Widget? prefix, Widget? suffix}) {
  final shape = BorderRadius.circular(17);
  final none = OutlineInputBorder(borderRadius: shape, borderSide: BorderSide.none);
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: AppColors.textMuted, fontSize: 14.5, fontWeight: FontWeight.w400),
    prefixIcon: prefix,
    prefixIconConstraints: const BoxConstraints(minWidth: 50, minHeight: 24),
    suffixIcon: suffix,
    filled: true,
    fillColor: WidgetStateColor.resolveWith((s) => s.contains(WidgetState.focused) ? AppColors.surface : AppColors.surfaceSubtle),
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    border: none,
    enabledBorder: none,
    disabledBorder: none,
    focusedBorder: OutlineInputBorder(borderRadius: shape, borderSide: BorderSide(color: AppColors.action, width: 2)),
  );
}

/// Labelled filled field: white with a blue ring while focused.
final class StartField extends StatelessWidget {
  const StartField(
    this.label, {
    super.key,
    this.controller,
    this.icon,
    this.hint,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.autofillHints,
    this.readOnly = false,
    this.onTap,
    this.initialValue,
    this.top = 19,
  });

  final String label;
  final TextEditingController? controller;
  final IconData? icon;
  final String? hint;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final Iterable<String>? autofillHints;
  final bool readOnly;
  final VoidCallback? onTap;
  final String? initialValue;
  final double top;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StartLabel(label, top: top),
          Semantics(
            label: label,
            child: TextFormField(
              key: initialValue == null ? null : ValueKey('$label/$initialValue'),
              controller: controller,
              initialValue: initialValue,
              keyboardType: keyboardType,
              textCapitalization: textCapitalization,
              autofillHints: autofillHints,
              readOnly: readOnly,
              onTap: onTap,
              style: TextStyle(color: readOnly && onTap == null ? AppColors.textMuted : AppColors.textPrimary, fontSize: 14.5, fontWeight: FontWeight.w700),
              decoration: _filled(hint: hint, prefix: icon == null ? null : Icon(icon, size: 19, color: AppColors.textMuted)),
            ),
          ),
        ],
      );
}

final class StartLabel extends StatelessWidget {
  const StartLabel(this.text, {super.key, this.top = 19});

  final String text;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: top, bottom: 7),
        child: ExcludeSemantics(child: Text(text, style: TextStyle(color: AppColors.textMuted, fontSize: 13.5, fontWeight: FontWeight.w600))),
      );
}

/// Mobile number with an editable country code in front.
final class PhoneField extends StatelessWidget {
  const PhoneField({super.key, required this.controller, required this.isdCode, required this.onIsdChanged, this.enabled = true, this.autofocus = false, this.onSubmitted});

  final TextEditingController controller;
  final String isdCode;
  final ValueChanged<String> onIsdChanged;
  final bool enabled;
  final bool autofocus;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Mobile number',
        child: TextField(
          controller: controller,
          enabled: enabled,
          autofocus: autofocus,
          keyboardType: TextInputType.phone,
          autofillHints: const [AutofillHints.telephoneNumberNational],
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
          onSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
          style: TextStyle(color: AppColors.textPrimary, fontSize: 14.5, fontWeight: FontWeight.w700),
          decoration: _filled(
            hint: '10-digit mobile',
            prefix: Padding(
              padding: const EdgeInsets.only(left: 17, right: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.phone_outlined, size: 19, color: AppColors.textPrimary),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 38,
                    child: Semantics(
                      label: 'Country code',
                      child: TextFormField(
                        initialValue: isdCode,
                        enabled: enabled,
                        onChanged: onIsdChanged,
                        keyboardType: TextInputType.phone,
                        style: TextStyle(color: AppColors.textMuted, fontSize: 14.5, fontWeight: FontWeight.w700),
                        decoration: const InputDecoration(
                          isDense: true,
                          filled: false,
                          contentPadding: EdgeInsets.zero,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          disabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

/// Six boxes over one real text field, so paste and SMS autofill still work.
final class OtpBoxes extends StatefulWidget {
  const OtpBoxes({super.key, required this.controller, this.enabled = true, this.onSubmitted, this.height = 60});

  final TextEditingController controller;
  final bool enabled;
  final VoidCallback? onSubmitted;
  final double height;

  @override
  State<OtpBoxes> createState() => _OtpBoxesState();
}

final class _OtpBoxesState extends State<OtpBoxes> {
  final _focus = FocusNode();
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_changed);
    widget.controller.addListener(_changed);
    WidgetsBinding.instance.addPostFrameCallback((_) => _focusNow());
  }

  @override
  void didUpdateWidget(OtpBoxes old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
    // The field is disabled while a request runs; bring the keyboard back after.
    if (!old.enabled && widget.enabled) WidgetsBinding.instance.addPostFrameCallback((_) => _focusNow());
  }

  void _focusNow() {
    if (mounted && widget.enabled && !_focus.hasFocus) _focus.requestFocus();
  }

  void _changed() {
    if (!mounted) return;
    final complete = widget.controller.text.length >= 6;
    if (!complete) _submitted = false;
    setState(() {});
    // Submit once as soon as the sixth digit lands (typed, pasted or SMS autofill).
    if (complete && !_submitted && widget.enabled && widget.onSubmitted != null) {
      _submitted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.enabled) widget.onSubmitted!();
      });
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    _focus.dispose();
    super.dispose();
  }

  void _tap() {
    if (!widget.enabled) return;
    _focus.requestFocus();
    SystemChannels.textInput.invokeMethod<void>('TextInput.show');
  }

  @override
  Widget build(BuildContext context) {
    final code = widget.controller.text;
    return AutofillGroup(
      child: SizedBox(
        height: widget.height,
        child: Stack(
          children: [
            // The real field sits underneath, normal size, invisible text.
            Positioned.fill(
              child: Semantics(
                label: '6-digit code',
                textField: true,
                child: TextField(
                  controller: widget.controller,
                  focusNode: _focus,
                  enabled: widget.enabled,
                  autofocus: true,
                  expands: true,
                  maxLines: null,
                  minLines: null,
                  showCursor: false,
                  enableInteractiveSelection: false,
                  autocorrect: false,
                  enableSuggestions: false,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                  style: const TextStyle(color: Colors.transparent, fontSize: 16),
                  decoration: const InputDecoration(
                    filled: false,
                    counterText: '',
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
              ),
            ),
            // Boxes on top, tapping them always brings the keyboard back.
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _tap,
                child: ExcludeSemantics(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < 6; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: Builder(builder: (_) {
                            final active = _focus.hasFocus && i == (code.length > 5 ? 5 : code.length);
                            return Container(
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: active ? AppColors.surface : AppColors.surfaceSubtle,
                                borderRadius: BorderRadius.circular(15),
                                border: Border.all(color: active ? AppColors.action : Colors.transparent, width: 2),
                              ),
                              child: Text(i < code.length ? code[i] : '', style: TextStyle(color: AppColors.textPrimary, fontSize: 24, fontWeight: FontWeight.w800)),
                            );
                          }),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Resend code in 0:24", then a button.
final class ResendLine extends StatelessWidget {
  const ResendLine({super.key, required this.seconds, required this.onResend});

  final int seconds;
  final VoidCallback? onResend;

  @override
  Widget build(BuildContext context) => Center(
        child: seconds > 0
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text('Resend code in ${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}', style: TextStyle(color: AppColors.textMuted, fontSize: 14.5)),
              )
            : TextButton(onPressed: onResend, child: const Text('Resend code', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700))),
      );
}
