import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/auth/session_user.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/auth/presentation/auth_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/shared/widgets/design/wash_page.dart';

final class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.redirect, this.embedded = false});

  final String? redirect;
  final bool embedded;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

final class _LoginScreenState extends ConsumerState<LoginScreen> with OtpCountdown {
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

  Future<void> _sendOtp() async {
    final phone = _phoneController.text.trim();
    if (!RegExp(r'^[0-9]{10}$').hasMatch(phone)) {
      _toast('Phone number must be 10 digits');
      return;
    }
    setState(() => _loading = true);
    try {
      final res = await ref.read(authStateProvider.notifier).sendOtp(phone, _isdCode);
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
        context.go('${RoutePaths.signup}?redirect=${widget.redirect ?? ''}');
      } else if (widget.redirect != null && widget.redirect!.isNotEmpty) {
        context.go(widget.redirect!);
      } else if (context.canPop()) {
        // Stay on the page that opened login (checkout, booking, etc.).
        context.pop(true);
      } else {
        context.go(RoutePaths.home);
      }
    } catch (e) {
      _toast(e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toast(String message, {bool success = false}) {
    if (mounted) authToast(context, message, success: success);
  }

  void _changePhone() => setState(() {
        _step = 1;
        _otpController.clear();
      });

  @override
  Widget build(BuildContext context) {
    final code = _step == 2;
    return PopScope(
      canPop: !code,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _changePhone();
      },
      child: WashPage(
        // Back from the code step returns to the number, so it can be changed.
        onBack: code ? _changePhone : (widget.embedded ? null : () => dsGoBack(context)),
        children: code
            ? [
                StartHeading('Enter the code', 'Sent to $_isdCode ${_phoneController.text}'),
                const SizedBox(height: 23),
                OtpBoxes(controller: _otpController, enabled: !_loading, onSubmitted: _verifyOtp),
                const SizedBox(height: 25),
                DsButton('Verify and log in', loading: _loading, onPressed: _verifyOtp),
                const SizedBox(height: 9),
                ResendLine(seconds: resendIn, onResend: _loading ? null : _sendOtp),
              ]
            : [
                const StartHeading('Welcome back', 'We will send a one-time password to verify your number.'),
                const StartLabel('Mobile number'),
                PhoneField(controller: _phoneController, isdCode: _isdCode, onIsdChanged: (v) => _isdCode = v, autofocus: true, onSubmitted: _sendOtp),
                const SizedBox(height: 23),
                DsButton('Send OTP', loading: _loading, onPressed: _sendOtp),
                const SizedBox(height: 9),
                Center(
                  child: TextButton(
                    onPressed: () => context.push(widget.redirect?.isNotEmpty == true ? '${RoutePaths.signup}?redirect=${Uri.encodeComponent(widget.redirect!)}' : RoutePaths.signup),
                    child: Text.rich(
                      TextSpan(text: 'New here? ', style: TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w400), children: [
                        TextSpan(text: 'Create account', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
                      ]),
                      style: const TextStyle(fontSize: 14.5),
                    ),
                  ),
                ),
              ],
      ),
    );
  }
}

/// Create an account (name and number, then the same one-time code as log in),
/// and complete the profile of a signed-in patient.
final class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key, this.redirect, this.goBack = false});

  final String? redirect;

  /// Opened on top of a half-filled form: go back to it instead of opening [redirect] afresh.
  final bool goBack;

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

final class _SignupScreenState extends ConsumerState<SignupScreen> with OtpCountdown {
  final _fName = TextEditingController();
  final _lName = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _otp = TextEditingController();
  String _isdCode = '+91';
  bool _codeStep = false;
  String? _gender;
  DateTime? _dob;
  bool _loading = false;
  bool _fieldsSeeded = false;

  @override
  void dispose() {
    _fName.dispose();
    _lName.dispose();
    _email.dispose();
    _phone.dispose();
    _otp.dispose();
    super.dispose();
  }

  /// Fills the form from the account, keeping anything already typed here.
  void _seedFields(SessionUser user) {
    if (_fieldsSeeded) return;
    _fieldsSeeded = true;
    final placeholder = user.needsProfileCompletion;
    if (_fName.text.trim().isEmpty) _fName.text = placeholder ? '' : (user.fName ?? '');
    if (_lName.text.trim().isEmpty) _lName.text = placeholder ? '' : (user.lName ?? '');
    _email.text = user.email ?? '';
    final gender = user.raw['gender']?.toString();
    if (gender != null && const ['Male', 'Female', 'Other'].contains(gender)) _gender ??= gender;
    final dobRaw = user.raw['dob']?.toString();
    if (dobRaw != null && dobRaw.isNotEmpty) {
      _dob = DateTime.tryParse(dobRaw);
    }
  }

  String get _dobLabel {
    if (_dob == null) return '';
    final d = _dob!;
    final mm = d.month.toString().padLeft(2, '0');
    final dd = d.day.toString().padLeft(2, '0');
    return '${d.year}-$mm-$dd';
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(now.year - 25),
      firstDate: DateTime(1920),
      lastDate: now,
      helpText: 'Date of birth',
    );
    if (picked != null && mounted) setState(() => _dob = picked);
  }

  bool _namesGiven() {
    if (_fName.text.trim().isEmpty) {
      _toast('First name is required');
      return false;
    }
    if (_lName.text.trim().isEmpty) {
      _toast('Last name is required');
      return false;
    }
    if (_gender == null || _gender!.isEmpty) {
      _toast('Please select your gender');
      return false;
    }
    return true;
  }

  Future<void> _sendOtp() async {
    if (!_namesGiven()) return;
    final phone = _phone.text.trim();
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
      setState(() => _codeStep = true);
      startCountdown();
      _toast('OTP sent to your phone', success: true);
    } catch (e) {
      _toast(e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _verifyOtp() async {
    final otp = _otp.text.trim();
    if (otp.length != 6) {
      _toast('Enter a valid 6-digit OTP');
      return;
    }
    setState(() => _loading = true);
    try {
      final user = await ref.read(authStateProvider.notifier).loginWithOtp(_phone.text.trim(), _isdCode, otp);
      if (!mounted) return;
      if (user.needsProfileCompletion) {
        // Stay here: the profile form keeps the name and gender typed above.
        setState(() => _codeStep = false);
      } else {
        _leave();
      }
    } catch (e) {
      _toast(e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _leave() {
    if (widget.goBack && context.canPop()) {
      context.pop();
    } else {
      context.go(widget.redirect?.isNotEmpty == true ? widget.redirect! : RoutePaths.home);
    }
  }

  Future<void> _submit() async {
    if (!_namesGiven()) return;
    if (_dob == null) {
      _toast('Date of birth is required');
      return;
    }

    setState(() => _loading = true);
    try {
      final payload = <String, dynamic>{
        'f_name': _fName.text.trim(),
        'l_name': _lName.text.trim(),
        'gender': _gender,
        'dob': _dobLabel,
      };
      final email = _email.text.trim();
      if (email.isNotEmpty) payload['email'] = email;

      await ref.read(authStateProvider.notifier).updateProfile(payload);
      if (!mounted) return;
      _toast('Profile updated successfully', success: true);
      _leave();
    } catch (e) {
      if (mounted) _toast(e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toast(String message, {bool success = false}) {
    if (mounted) authToast(context, message, success: success);
  }

  List<Widget> _nameFields() => [
        StartField('First name', controller: _fName, icon: Icons.person_outline_rounded, textCapitalization: TextCapitalization.words, autofillHints: const [AutofillHints.givenName], top: 13),
        StartField('Last name', controller: _lName, icon: Icons.person_outline_rounded, textCapitalization: TextCapitalization.words, autofillHints: const [AutofillHints.familyName]),
      ];

  List<Widget> _genderChoice() => [
        const StartLabel('Gender'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final g in const ['Female', 'Male', 'Other']) DsChoice(label: g, selected: _gender == g, onTap: () => setState(() => _gender = g)),
          ],
        ),
      ];

  Widget _legal(String verb) {
    TextSpan plain(String t) => TextSpan(text: t);
    WidgetSpan link(String t, String path) => WidgetSpan(
          alignment: PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          child: Semantics(
            link: true,
            child: GestureDetector(
              onTap: () => context.push(path),
              child: Text(t, style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, fontSize: 12.5)),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Text.rich(
        TextSpan(children: [plain('By $verb, you agree to our '), link('Terms of Use', RoutePaths.terms), plain(' and '), link('Privacy Policy', RoutePaths.privacyPolicy)]),
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, height: 1.6),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).user;

    if (user == null && _codeStep) {
      void back() => setState(() {
            _codeStep = false;
            _otp.clear();
          });
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) back();
        },
        child: WashPage(
          onBack: back,
          children: [
            StartHeading('Enter the code', 'Sent to $_isdCode ${_phone.text}'),
            const SizedBox(height: 23),
            OtpBoxes(controller: _otp, enabled: !_loading, onSubmitted: _verifyOtp),
            const SizedBox(height: 25),
            DsButton('Verify and log in', loading: _loading, onPressed: _verifyOtp),
            const SizedBox(height: 9),
            ResendLine(seconds: resendIn, onResend: _loading ? null : _sendOtp),
          ],
        ),
      );
    }

    if (user == null) {
      return WashPage(
        title: 'Create account',
        onBack: () => dsGoBack(context),
        bottom: DsButton('Send OTP', loading: _loading, onPressed: _sendOtp),
        children: [
          ..._nameFields(),
          const StartLabel('Mobile number'),
          PhoneField(controller: _phone, isdCode: _isdCode, onIsdChanged: (v) => _isdCode = v),
          ..._genderChoice(),
          _legal('continuing'),
        ],
      );
    }

    _seedFields(user);
    return WashPage(
      title: user.needsProfileCompletion ? 'Create account' : 'Complete your profile',
      onBack: () => dsGoBack(context),
      bottom: DsButton('Save profile', loading: _loading, onPressed: _submit),
      children: [
        ..._nameFields(),
        StartField('Mobile number', initialValue: user.phone ?? '', icon: Icons.phone_outlined, readOnly: true),
        ..._genderChoice(),
        StartField('Date of birth', initialValue: _dobLabel, hint: 'Select date of birth', icon: Icons.calendar_today_outlined, readOnly: true, onTap: _pickDob),
        StartField('Email (optional)', controller: _email, icon: Icons.mail_outline_rounded, keyboardType: TextInputType.emailAddress, autofillHints: const [AutofillHints.email]),
        if ((user.username ?? '').isNotEmpty) StartField('Medislash ID', initialValue: user.username, icon: Icons.badge_outlined, readOnly: true),
        _legal('saving'),
        Center(child: TextButton(onPressed: () => context.go(RoutePaths.home), child: const Text('Skip for now', style: TextStyle(fontWeight: FontWeight.w600)))),
      ],
    );
  }
}
