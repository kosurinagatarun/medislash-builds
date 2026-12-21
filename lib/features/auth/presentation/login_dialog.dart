import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/auth/presentation/auth_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';

/// Result of [showLoginDialog].
enum LoginDialogResult {
  /// Logged in and profile is complete — stay on current screen.
  success,

  /// Logged in but profile needs completion — caller may navigate to signup.
  needsProfile,

  /// User dismissed without logging in.
  cancelled,
}

/// In-place phone + OTP login without leaving the current route.
Future<LoginDialogResult> showLoginDialog(BuildContext context) async {
  final result = await showDialog<LoginDialogResult>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => const _LoginDialog(),
  );
  return result ?? LoginDialogResult.cancelled;
}

/// Convenience: show login dialog if needed; returns `true` when the user is
/// (or becomes) logged in with a complete profile.
Future<bool> ensureLoggedInDialog(
  BuildContext context,
  WidgetRef ref, {
  String? signupRedirect,
}) async {
  if (ref.read(authStateProvider).isLoggedIn) {
    final user = ref.read(authStateProvider).user;
    if (user != null && user.needsProfileCompletion) {
      final path = signupRedirect ?? '';
      await context.push('${RoutePaths.signup}?back=1&redirect=${Uri.encodeComponent(path)}');
      return ref.read(authStateProvider).isLoggedIn &&
          !(ref.read(authStateProvider).user?.needsProfileCompletion ?? true);
    }
    return true;
  }

  final result = await showLoginDialog(context);
  if (!context.mounted) return false;

  if (result == LoginDialogResult.needsProfile) {
    final path = signupRedirect ?? '';
    await context.push('${RoutePaths.signup}?back=1&redirect=${Uri.encodeComponent(path)}');
    return ref.read(authStateProvider).isLoggedIn &&
        !(ref.read(authStateProvider).user?.needsProfileCompletion ?? true);
  }

  return result == LoginDialogResult.success;
}

final class _LoginDialog extends ConsumerStatefulWidget {
  const _LoginDialog();

  @override
  ConsumerState<_LoginDialog> createState() => _LoginDialogState();
}

final class _LoginDialogState extends ConsumerState<_LoginDialog> with OtpCountdown {
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();
  String _isdCode = '+91';
  int _step = 1;
  bool _loading = false;

  @override
  void dispose() {
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  void _toast(String message, {bool success = false}) {
    if (mounted) authToast(context, message, success: success);
  }

  Future<void> _sendOtp() async {
    final phone = _phoneController.text.trim();
    if (!RegExp(r'^[0-9]{10}$').hasMatch(phone)) {
      _toast('Phone number must be 10 digits');
      return;
    }
    setState(() => _loading = true);
    try {
      final res = await ref.read(authStateProvider.notifier).sendOtp(phone, _isdCode);
      // "Please wait" means a code went out moments ago: let them type it.
      final justSent = res.message?.startsWith('Please wait before') ?? false;
      if (!res.isSuccessful && !justSent) throw ApiException(res.message ?? 'Could not send OTP');
      setState(() => _step = 2);
      startCountdown();
      _toast('OTP sent to your phone', success: true);
    } catch (e) {
      _toast(e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _verifyOtp() async {
    final otp = _otpController.text.trim();
    if (otp.length != 6) {
      _toast('Enter a valid 6-digit OTP');
      return;
    }
    setState(() => _loading = true);
    try {
      final user = await ref.read(authStateProvider.notifier).loginWithOtp(
            _phoneController.text.trim(),
            _isdCode,
            otp,
          );
      if (!mounted) return;
      if (user.needsProfileCompletion) {
        Navigator.of(context).pop(LoginDialogResult.needsProfile);
      } else {
        Navigator.of(context).pop(LoginDialogResult.success);
      }
    } catch (e) {
      _toast(e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final code = _step == 2;
    return Dialog(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(code ? 'Enter the code' : 'Log in to continue',
                          style: TextStyle(color: AppColors.textPrimary, fontSize: 21, fontWeight: FontWeight.w700, letterSpacing: -0.4)),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: _loading ? null : () => Navigator.of(context).pop(LoginDialogResult.cancelled),
                    icon: Icon(Icons.close_rounded, color: AppColors.textMuted),
                  ),
                ],
              ),
              Text(
                code ? 'Sent to $_isdCode ${_phoneController.text}' : 'We will send a one-time password to verify your number.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 13.5, height: 1.45),
              ),
              if (!code) ...[
                const StartLabel('Mobile number', top: 16),
                PhoneField(controller: _phoneController, isdCode: _isdCode, onIsdChanged: (v) => _isdCode = v, enabled: !_loading, autofocus: true, onSubmitted: _sendOtp),
                const SizedBox(height: 18),
                DsButton('Send OTP', loading: _loading, onPressed: _sendOtp),
              ] else ...[
                const SizedBox(height: 18),
                OtpBoxes(controller: _otpController, enabled: !_loading, onSubmitted: _verifyOtp, height: 52),
                const SizedBox(height: 18),
                DsButton('Verify and log in', loading: _loading, onPressed: _verifyOtp),
                const SizedBox(height: 6),
                ResendLine(seconds: resendIn, onResend: _loading ? null : _sendOtp),
                TextButton(
                  onPressed: _loading
                      ? null
                      : () => setState(() {
                            _step = 1;
                            _otpController.clear();
                          }),
                  child: const Text('Change number'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
