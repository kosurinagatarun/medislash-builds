import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/account/presentation/account_screens.dart';
import 'package:medislashapk/features/account/presentation/account_ui.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';

/// Website `UserProfile.jsx` — full editable profile (not Medislash ID only).
final class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

final class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _fName = TextEditingController();
  final _lName = TextEditingController();
  final _email = TextEditingController();
  final _city = TextEditingController();
  final _state = TextEditingController();
  final _postal = TextEditingController();
  final _address = TextEditingController();
  String? _gender;
  DateTime? _dob;
  bool _loading = false;
  bool _uploading = false;
  bool _seeded = false;
  String _username = '';
  String _phone = '';

  @override
  void dispose() {
    _fName.dispose();
    _lName.dispose();
    _email.dispose();
    _city.dispose();
    _state.dispose();
    _postal.dispose();
    _address.dispose();
    super.dispose();
  }

  String? _normalizeGender(String? raw) {
    final g = (raw ?? '').trim();
    if (g.isEmpty) return null;
    final lower = g.toLowerCase();
    if (lower == 'male' || lower == 'm') return 'Male';
    if (lower == 'female' || lower == 'f') return 'Female';
    if (lower == 'other') return 'Other';
    return null;
  }

  void _seed(Map<String, dynamic> user) {
    if (_seeded) return;
    _seeded = true;
    final fn = acText(user['f_name']);
    final ln = acText(user['l_name']);
    final placeholder = (fn.isEmpty && ln.isEmpty) || (fn == 'Medislash' && ln == 'User');
    _fName.text = placeholder ? '' : fn;
    _lName.text = placeholder ? '' : ln;
    _email.text = acText(user['email']);
    _city.text = acText(user['city']);
    _state.text = acText(user['state']);
    _postal.text = acText(user['postal_code']);
    _address.text = acText(user['address']);
    _gender = _normalizeGender(user['gender']?.toString());
    final dobRaw = acText(user['dob']);
    if (dobRaw.isNotEmpty) _dob = DateTime.tryParse(dobRaw.split(' ').first);
    _username = acText(user['username']);
    _phone = acPhone(user['isd_code'], user['phone']);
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

  Future<void> _pickGender() async {
    final picked = await acChoose(context, title: 'Gender', options: const {'Female': 'Female', 'Male': 'Male', 'Other': 'Other'}, selected: _gender);
    if (picked != null && mounted) setState(() => _gender = picked);
  }

  Future<void> _editAddress() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Address', style: TextStyle(color: AppColors.textPrimary, fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              DsGroup(children: [
                DsFieldRow('City', controller: _city, textCapitalization: TextCapitalization.words),
                DsFieldRow('State', controller: _state, textCapitalization: TextCapitalization.words),
                DsFieldRow('Postal code', controller: _postal, keyboardType: TextInputType.number),
                DsFieldRow('Address', controller: _address, textCapitalization: TextCapitalization.sentences),
              ]),
              const SizedBox(height: 14),
              DsButton('Done', arrow: false, onPressed: () => Navigator.pop(ctx)),
              const DsFootnote('Tap Save on your profile to keep these changes.'),
            ]),
          ),
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _changePhoto() async {
    final user = ref.read(authStateProvider).user;
    if (user == null || _uploading) return;
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.image);
      final path = result?.files.firstOrNull?.path;
      if (path == null || !mounted) return;
      setState(() => _uploading = true);
      final res = await ref.read(apiClientProvider).postMultipart(
        ApiEndpoints.updateUser,
        fields: {'id': user.id},
        files: {'image': ApiClient.filePart(path)},
      );
      if (!res.isSuccessful) throw ApiException(res.message ?? 'Could not update photo');
      ref.invalidate(profileProvider);
      if (mounted) acToast(context, 'Photo updated');
    } catch (e) {
      if (mounted) acToast(context, e.toString());
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    final fName = _fName.text.trim();
    final lName = _lName.text.trim();
    if (fName.isEmpty) return acToast(context, 'First name is required');
    if (lName.isEmpty) return acToast(context, 'Last name is required');
    if (_gender == null || _gender!.isEmpty) return acToast(context, 'Please select gender');
    if (_dob == null) return acToast(context, 'Date of birth is required');

    setState(() => _loading = true);
    try {
      final payload = <String, dynamic>{
        'f_name': fName,
        'l_name': lName,
        'gender': _gender,
        'dob': DateFormat('yyyy-MM-dd').format(_dob!),
        'email': _email.text.trim(),
        'city': _city.text.trim(),
        'state': _state.text.trim(),
        'postal_code': _postal.text.trim(),
        'address': _address.text.trim(),
      };
      await ref.read(authStateProvider.notifier).updateProfile(payload);
      ref.invalidate(profileProvider);
      if (!mounted) return;
      acToast(context, 'Profile updated successfully');
      context.pop();
    } catch (e) {
      if (mounted) acToast(context, e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authStateProvider);
    if (!auth.isLoggedIn) return const AcLoginRequired(title: 'Edit profile', redirect: RoutePaths.editProfile);

    final profile = ref.watch(profileProvider);
    if (!_seeded && profile.isLoading && !profile.hasValue) {
      return const AcScreen(title: 'Edit profile', body: LoadingView());
    }
    // On an error the stored session keeps the form editable.
    final data = <String, dynamic>{...auth.user!.raw, ...?profile.valueOrNull};
    data['username'] ??= auth.user!.username;
    data['phone'] ??= auth.user!.phone;
    _seed(data);
    final image = acText(data['image']);
    final name = '${_fName.text} ${_lName.text}'.trim();

    return AcScreen(
      title: 'Edit profile',
      actions: [AcHeaderAction('Save', loading: _loading, onTap: _save)],
      children: [
        const SizedBox(height: 2),
        // Photo and caption are one button.
        Center(
          child: Semantics(
            button: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: _uploading ? null : _changePhoto,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  AcAvatar(name: name.isEmpty ? auth.user!.displayName : name, imageUrl: image.isEmpty ? null : resolveMediaUrl(image), size: 92),
                  const SizedBox(height: 8),
                  Text(_uploading ? 'Uploading…' : 'Change photo', style: TextStyle(color: AppColors.primary, fontSize: 12.5, fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
          ),
        ),
        const DsLabel('Details', top: 16),
        DsGroup(children: [
          DsFieldRow('First name', controller: _fName, hint: 'Required', textCapitalization: TextCapitalization.words),
          DsFieldRow('Last name', controller: _lName, hint: 'Required', textCapitalization: TextCapitalization.words),
          // The mobile number is the login and cannot be changed here.
          DsFieldRow('Mobile', key: ValueKey(_phone), initialValue: _phone, enabled: false),
          DsFieldRow('Email', controller: _email, hint: 'Optional', keyboardType: TextInputType.emailAddress),
        ]),
        const DsLabel('Health'),
        DsGroup(children: [
          acValueRow('Gender', _gender ?? 'Required', onTap: _pickGender),
          acValueRow('Date of birth', _dob == null ? 'Required' : DateFormat('d MMM yyyy').format(_dob!), onTap: _pickDob),
          acValueRow('City', _city.text.trim().isEmpty ? 'Add' : _city.text.trim(), onTap: _editAddress),
        ]),
        const SizedBox(height: 10),
        AcActionCard('Delete account', danger: true, onTap: () => context.push(RoutePaths.deleteAccount)),
        if (_username.isNotEmpty) DsFootnote('MediSlash ID: $_username'),
      ],
    );
  }
}
