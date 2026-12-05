import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/account/presentation/account_screens.dart';
import 'package:medislashapk/features/book/presentation/booking_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';

String familyMemberName(Map<String, dynamic> member) {
  final name = '${member['f_name'] ?? ''} ${member['l_name'] ?? ''}'.trim();
  return name.isEmpty ? 'Family member' : name;
}

bool sameMemberId(dynamic a, dynamic b) {
  if (a == null || b == null) return false;
  return a.toString() == b.toString();
}

/// Mirrors website `FamilyMemberBookingPicker.jsx` for appointment / lab booking.
final class FamilyMemberBookingPicker extends ConsumerStatefulWidget {
  const FamilyMemberBookingPicker({
    super.key,
    required this.selectedMemberId,
    required this.onSelected,
    this.title = 'Who is the visit for?',
  });

  final dynamic selectedMemberId;
  final ValueChanged<Map<String, dynamic>?> onSelected;
  final String title;

  @override
  ConsumerState<FamilyMemberBookingPicker> createState() => _FamilyMemberBookingPickerState();
}

final class _FamilyMemberBookingPickerState extends ConsumerState<FamilyMemberBookingPicker> {
  bool _showAddForm = false;
  bool _adding = false;
  String _isdCode = '+91';
  String? _gender;
  DateTime? _dob;
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _phone = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Always refresh so booking screens see the latest members.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ref.read(authStateProvider).isLoggedIn) {
        ref.invalidate(familyMembersProvider);
      }
    });
  }

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    _phone.dispose();
    super.dispose();
  }

  String get _dobLabel {
    if (_dob == null) return '';
    return DateFormat('yyyy-MM-dd').format(_dob!);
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

  void _resetForm() {
    _firstName.clear();
    _lastName.clear();
    _phone.clear();
    _gender = null;
    _dob = null;
    _isdCode = '+91';
  }

  Future<void> _addMember() async {
    final user = ref.read(authStateProvider).user;
    if (user == null || user.token.isEmpty) {
      _toast('Please log in to add a family member');
      return;
    }

    final fName = _firstName.text.trim();
    final lName = _lastName.text.trim();
    final phone = _phone.text.trim();
    if (fName.isEmpty) {
      _toast('First name is required');
      return;
    }
    if (lName.isEmpty) {
      _toast('Last name is required');
      return;
    }
    if (!RegExp(r'^[0-9]{10}$').hasMatch(phone)) {
      _toast('Phone number must be 10 digits');
      return;
    }
    if (_gender == null || _gender!.isEmpty) {
      _toast('Please select gender');
      return;
    }
    if (_dob == null) {
      _toast('Date of birth is required');
      return;
    }

    setState(() => _adding = true);
    try {
      final res = await ref.read(apiClientProvider).post(
            ApiEndpoints.addFamilyMember,
            auth: true,
            data: {
              'user_id': user.id,
              'f_name': fName,
              'l_name': lName,
              'phone': phone,
              'isd_code': _isdCode,
              'gender': _gender,
              'dob': _dobLabel,
            },
          );

      if (res.sessionExpired) {
        _toast('Session expired. Please log in again.');
        return;
      }
      if (!res.isSuccessful) {
        throw ApiException(res.message ?? 'Could not add family member');
      }

      // Website: res.data?.id ?? res.id
      dynamic memberId = res.mapData?['id'];
      if (memberId == null && res.data is Map) {
        memberId = (res.data as Map)['id'];
      }
      if (memberId == null && res.data is num) {
        memberId = res.data;
      }
      if (memberId == null) {
        // Some APIs nest under data.family_member / return only a message.
        final raw = res.data;
        if (raw is Map) {
          memberId = raw['family_member_id'] ?? raw['member_id'];
        }
      }

      ref.invalidate(familyMembersProvider);
      final refreshed = await ref.read(familyMembersProvider.future);
      Map<String, dynamic>? created;
      if (memberId != null) {
        created = refreshed.cast<Map<String, dynamic>?>().firstWhere(
              (m) => sameMemberId(m?['id'], memberId),
              orElse: () => null,
            );
        created ??= {
          'id': memberId,
          'f_name': fName,
          'l_name': lName,
          'phone': phone,
          'isd_code': _isdCode,
          'gender': _gender,
          'dob': _dobLabel,
        };
      } else if (refreshed.isNotEmpty) {
        // Fallback: pick newly matching name/phone if ID missing in response.
        created = refreshed.cast<Map<String, dynamic>?>().firstWhere(
              (m) =>
                  (m?['phone']?.toString() == phone) &&
                  (m?['f_name']?.toString().trim() == fName),
              orElse: () => refreshed.isNotEmpty ? refreshed.last : null,
            );
      }

      if (created == null || created['id'] == null) {
        throw ApiException('Family member saved but ID was missing. Please refresh and try again.');
      }

      widget.onSelected(created);
      if (mounted) {
        setState(() {
          _showAddForm = false;
          _resetForm();
        });
        _toast('Family member added', success: true);
      }
    } catch (e) {
      if (mounted) _toast(e.toString());
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  void _toast(String message, {bool success = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: success ? Colors.green.shade700 : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authStateProvider);
    final membersAsync = ref.watch(familyMembersProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.title, style: TextStyle(color: AppColors.textPrimary, fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        if (!auth.isLoggedIn)
          Text(
            'Log in to choose or add a family member for this booking.',
            style: TextStyle(color: AppColors.textMuted),
          )
        else if (_showAddForm)
          _buildAddForm()
        else
          membersAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: LinearProgressIndicator(),
            ),
            error: (e, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(e.toString(), style: TextStyle(color: Theme.of(context).colorScheme.error)),
                TextButton(
                  onPressed: () => ref.invalidate(familyMembersProvider),
                  child: const Text('Retry'),
                ),
              ],
            ),
            data: (members) => _buildMemberList(members),
          ),
      ],
    );
  }

  Widget _buildMemberList(List<Map<String, dynamic>> members) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final member in members)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: RadioTile(
              icon: Icons.person_outline_rounded,
              title: familyMemberName(member),
              subtitle: [member['relation'], member['gender']].map((e) => e?.toString().trim() ?? '').where((e) => e.isNotEmpty && e != 'null').join(' · '),
              selected: sameMemberId(widget.selectedMemberId, member['id']),
              onTap: () => widget.onSelected(member),
            ),
          ),
        RadioTile(
          icon: Icons.add_rounded,
          title: 'Add family member',
          selected: false,
          radio: false,
          onTap: () => setState(() => _showAddForm = true),
        ),
        if (members.isEmpty) const DsFootnote('Add who this appointment is for.'),
      ],
    );
  }

  Widget _buildAddForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Add family member',
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        const Divider(height: 24),
        TextField(
          controller: _firstName,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'First name *'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _lastName,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Last name *'),
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 92,
              child: TextFormField(
                initialValue: _isdCode,
                decoration: const InputDecoration(labelText: 'Code'),
                onChanged: (v) => _isdCode = v.trim().isEmpty ? '+91' : v.trim(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                decoration: const InputDecoration(labelText: 'Phone *', hintText: '10-digit mobile'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                key: ValueKey(_gender ?? 'gender'),
                initialValue: _gender,
                decoration: const InputDecoration(labelText: 'Gender *'),
                items: const [
                  DropdownMenuItem(value: 'Male', child: Text('Male')),
                  DropdownMenuItem(value: 'Female', child: Text('Female')),
                ],
                onChanged: (v) => setState(() => _gender = v),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: InkWell(
                onTap: _pickDob,
                borderRadius: BorderRadius.circular(12),
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Date of birth *'),
                  child: Text(
                    _dob == null ? 'Select date' : _dobLabel,
                    style: TextStyle(
                      color: _dob == null ? AppColors.textMuted : null,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _adding
                    ? null
                    : () => setState(() {
                          _showAddForm = false;
                          _resetForm();
                        }),
                child: const Text('Cancel'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: FilledButton(
                onPressed: _adding ? null : _addMember,
                child: _adding
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Add'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
