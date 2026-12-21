import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/auth/session_user.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/account/presentation/account_screens.dart';
import 'package:medislashapk/features/account/presentation/account_ui.dart';
import 'package:medislashapk/features/account/presentation/vitals_screen.dart';
import 'package:medislashapk/features/book/presentation/appointment_screens.dart' show appointmentsProvider;
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/shared/widgets/family_member_booking_picker.dart';

bool _same(dynamic a, dynamic b) => acText(a).toLowerCase() == acText(b).toLowerCase();

/// The record the server keeps for the account holder.
bool isSelfMember(Map<String, dynamic> member, SessionUser user) =>
    acText(user.fName).isNotEmpty &&
    _same(member['f_name'], user.fName) &&
    _same(member['l_name'], user.lName) &&
    (acText(member['phone']).isEmpty || _same(member['phone'], user.phone));

int? _age(dynamic dob) {
  final d = acDate(dob);
  if (d == null) return null;
  final now = DateTime.now();
  var years = now.year - d.year;
  if (now.month < d.month || (now.month == d.month && now.day < d.day)) years--;
  return years < 0 ? null : years;
}

String _about(Map<String, dynamic> member) {
  final age = _age(member['dob']);
  final parts = [
    acText(member['relation']),
    acText(member['gender']),
    if (age != null) age == 1 ? '1 year' : '$age years',
  ].where((s) => s.isNotEmpty).toList();
  if (parts.isNotEmpty) return parts.join(' · ');
  final phone = acPhone(member['isd_code'], member['phone']);
  return phone.isEmpty ? 'Family member' : phone;
}

final class FamilyMembersScreen extends ConsumerStatefulWidget {
  const FamilyMembersScreen({super.key});

  @override
  ConsumerState<FamilyMembersScreen> createState() => _FamilyMembersScreenState();
}

final class _FamilyMembersScreenState extends ConsumerState<FamilyMembersScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).user;
    if (user == null) return const AcLoginRequired(title: 'Family members', redirect: RoutePaths.familyMembers);
    final members = ref.watch(familyMembersProvider);
    final add = DsButton('Add member', onPressed: () => context.push('/family-member/new'));

    return members.when(
      loading: () => const AcScreen(title: 'Family members', body: LoadingView()),
      error: (e, _) => AcScreen(title: 'Family members', body: ErrorStateView(message: e.toString(), onRetry: () => ref.invalidate(familyMembersProvider))),
      data: (list) {
        final selves = list.where((m) => isSelfMember(m, user)).toList();
        final self = selves.isEmpty ? null : selves.first;
        final others = [for (final m in list) if (!identical(m, self)) m];
        final count = others.length + 1;
        final q = _query.toLowerCase();
        final shown = [
          for (final m in others)
            if (q.isEmpty || '${familyMemberName(m)} ${acText(m['phone'])}'.toLowerCase().contains(q)) m,
        ];
        return AcScreen(
          title: 'Family members',
          bottom: add,
          onRefresh: () async => ref.invalidate(familyMembersProvider),
          children: [
            DsPromo(title: 'Care for everyone', subtitle: count == 1 ? '1 member in your family' : '$count members in your family', art: 'art_mom'),
            if (others.length > 6) ...[
              const SizedBox(height: 12),
              AcSearchField(hint: 'Search family members', onChanged: (v) => setState(() => _query = v.trim())),
            ],
            const SizedBox(height: 4),
            if (q.isEmpty)
              DsListRow(
                leading: acListTile(AcIcons.user, 0),
                title: self == null ? user.displayName : familyMemberName(self),
                subtitle: 'Self',
                trailing: acArrow(),
                onTap: () => context.push(self == null ? RoutePaths.editProfile : '/family-member/${self['id']}'),
              ),
            for (final (i, m) in shown.indexed)
              DsListRow(
                leading: acListTile(AcIcons.user, i + 1),
                title: familyMemberName(m),
                subtitle: _about(m),
                trailing: acArrow(),
                onTap: () => context.push('/family-member/${m['id']}'),
              ),
            if (q.isNotEmpty && shown.isEmpty) const DsFootnote('No member matches your search.'),
            const DsLabel('Why add family'),
            const DsChecklist([
              'Consult for them from your account',
              'Keep their reports and prescriptions together',
              'Switch patient while paying',
            ]),
          ],
        );
      },
    );
  }
}

/// A member's page. `new` and [edit] show the form.
final class FamilyMemberScreen extends ConsumerWidget {
  const FamilyMemberScreen({super.key, required this.memberId, this.edit = false});

  final String memberId;
  final bool edit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isNew = memberId == 'new';
    final title = isNew ? 'Add member' : (edit ? 'Edit member' : 'Family member');
    if (!ref.watch(authStateProvider).isLoggedIn) return AcLoginRequired(title: title, redirect: '/family-member/$memberId');
    if (isNew) return const _MemberForm();
    final members = ref.watch(familyMembersProvider);
    return members.when(
      loading: () => AcScreen(title: title, body: const LoadingView()),
      error: (e, _) => AcScreen(title: title, body: ErrorStateView(message: e.toString(), onRetry: () => ref.invalidate(familyMembersProvider))),
      data: (list) {
        final found = list.where((m) => '${m['id']}' == memberId);
        if (found.isEmpty) {
          return AcScreen(title: title, body: const EmptyStateView(title: 'Family member not found', icon: Icons.person_off_outlined));
        }
        return edit ? _MemberForm(member: found.first) : _MemberPage(member: found.first);
      },
    );
  }
}

final class _MemberPage extends ConsumerWidget {
  const _MemberPage({required this.member});

  final Map<String, dynamic> member;

  /// The server files a family booking under a patient with the same name and mobile.
  Map<String, dynamic>? _nextVisit(List<Map<String, dynamic>> appointments) {
    final today = DateUtils.dateOnly(DateTime.now());
    final upcoming = appointments.where((a) {
      final date = acDate(a['date']);
      if (date == null || date.isBefore(today)) return false;
      if (const ['completed', 'cancelled', 'rejected', 'visited'].contains(acText(a['status']).toLowerCase())) return false;
      if (!_same(a['patient_f_name'], member['f_name']) || !_same(a['patient_l_name'], member['l_name'])) return false;
      final phone = acText(a['patient_phone']);
      return phone.isEmpty || acText(member['phone']).isEmpty || phone == acText(member['phone']);
    }).toList()
      ..sort((a, b) => acText(a['date']).compareTo(acText(b['date'])));
    return upcoming.isEmpty ? null : upcoming.first;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = '${member['id']}';
    final name = familyMemberName(member);
    final first = acText(member['f_name']).isEmpty ? name : acText(member['f_name']);
    final gender = acText(member['gender']);
    final dob = acDate(member['dob']);
    final phone = acPhone(member['isd_code'], member['phone']);

    (String, String)? latest(String type, String label) {
      final rows = ref.watch(familyVitalsProvider((memberId: id, type: type, start: '', end: ''))).valueOrNull ?? const [];
      for (final row in rows) {
        final r = vitalReading(type, row);
        if (r != null) return (r.text, label);
      }
      return null;
    }

    final readings = [?latest('Blood Pressure', 'pressure'), ?latest('Sugar', 'sugar'), ?latest('Weight', 'weight')];
    final appointments = ref.watch(appointmentsProvider).valueOrNull;
    final visit = appointments == null ? null : _nextVisit(appointments);

    return AcScreen(
      title: name,
      actions: [AcHeaderAction('Edit', onTap: () => context.push('/family-member/$id?edit=1'))],
      bottom: DsButton('Consult for $first', onPressed: () => context.go(RoutePaths.doctors)),
      onRefresh: () async {
        ref.invalidate(familyMembersProvider);
        ref.invalidate(familyVitalsProvider);
        ref.invalidate(appointmentsProvider);
      },
      children: [
        const SizedBox(height: 4),
        Center(child: AcAvatar(name: name, size: 92)),
        const SizedBox(height: 12),
        DsGroup(children: [
          acValueRow('Relation', acText(member['relation']).isEmpty ? 'Not added' : acText(member['relation'])),
          acValueRow('Gender', gender.isEmpty ? 'Not added' : gender),
          acValueRow('Date of birth', dob == null ? 'Not added' : DateFormat('d MMM yyyy').format(dob)),
          acValueRow('Mobile', phone.isEmpty ? 'Not added' : phone),
        ]),
        const SizedBox(height: 10),
        DsGroup(children: [
          acRow(AcIcons.file, 0, 'Health records', onTap: () => context.push(RoutePaths.healthRecords)),
          acRow(AcIcons.pulse, 1, 'Vitals', onTap: () => context.push('${RoutePaths.vitals}?member=$id')),
        ]),
        if (readings.isNotEmpty) ...[
          const DsLabel('Latest readings'),
          DsStats(readings),
        ],
        if (appointments != null) ...[
          const DsLabel('Upcoming'),
          DsGroup(children: [
            visit == null
                ? acRow(AcIcons.clock, 0, 'No visit planned', subtitle: 'Consult a doctor', onTap: () => context.go(RoutePaths.doctors))
                : acRow(
                    AcIcons.clock,
                    0,
                    acDoctorName('${acText(visit['doct_f_name'])} ${acText(visit['doct_l_name'])}').isEmpty
                        ? 'Appointment'
                        : acDoctorName('${acText(visit['doct_f_name'])} ${acText(visit['doct_l_name'])}'),
                    subtitle: [acShortDate(visit['date']), acText(visit['time_slots']), acText(visit['status'])].where((s) => s.isNotEmpty).join(' · '),
                    onTap: () => context.push(RoutePaths.appointmentDetailPath('${visit['id']}')),
                  ),
          ]),
        ],
      ],
    );
  }
}

const kFamilyRelations = ['Father', 'Mother', 'Spouse', 'Son', 'Daughter', 'Brother', 'Sister', 'Grandparent', 'Other'];

final class _MemberForm extends ConsumerStatefulWidget {
  const _MemberForm({this.member});

  final Map<String, dynamic>? member;

  @override
  ConsumerState<_MemberForm> createState() => _MemberFormState();
}

final class _MemberFormState extends ConsumerState<_MemberForm> {
  final _fName = TextEditingController();
  final _lName = TextEditingController();
  final _phone = TextEditingController();
  String _isdCode = '+91';
  String? _gender;
  String? _relation;
  DateTime? _dob;
  bool _loading = false;

  bool get _isNew => widget.member == null;

  @override
  void initState() {
    super.initState();
    final m = widget.member;
    if (m == null) return;
    _fName.text = acText(m['f_name']);
    _lName.text = acText(m['l_name']);
    _phone.text = acText(m['phone']);
    if (acText(m['isd_code']).isNotEmpty) _isdCode = acText(m['isd_code']);
    _gender = acText(m['gender']).isEmpty ? null : acText(m['gender']);
    _relation = acText(m['relation']).isEmpty ? null : acText(m['relation']);
    _dob = acDate(m['dob']);
  }

  @override
  void dispose() {
    _fName.dispose();
    _lName.dispose();
    _phone.dispose();
    super.dispose();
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

  Future<void> _editCode() async {
    var code = _isdCode;
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Country code'),
        content: TextFormField(initialValue: code, keyboardType: TextInputType.phone, autofocus: true, onChanged: (v) => code = v),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, code), child: const Text('Done')),
        ],
      ),
    );
    if (picked != null && mounted) setState(() => _isdCode = picked.trim().isEmpty ? '+91' : picked.trim());
  }

  Future<void> _save() async {
    final user = ref.read(authStateProvider).user;
    if (user == null) return;
    if (_fName.text.trim().isEmpty || _lName.text.trim().isEmpty) return acToast(context, 'First and last name are required');
    if (!RegExp(r'^[0-9]{10}$').hasMatch(_phone.text.trim())) return acToast(context, 'Phone must be 10 digits');
    if (_gender == null || _dob == null) return acToast(context, 'Gender and date of birth are required');

    setState(() => _loading = true);
    try {
      final res = await ref.read(apiClientProvider).post(
            _isNew ? ApiEndpoints.addFamilyMember : ApiEndpoints.updateFamilyMember,
            auth: true,
            data: {
              'user_id': user.id,
              if (!_isNew) 'id': '${widget.member!['id']}',
              'f_name': _fName.text.trim(),
              'l_name': _lName.text.trim(),
              'phone': _phone.text.trim(),
              'isd_code': _isdCode,
              'gender': _gender,
              if (_relation != null) 'relation': _relation,
              'dob': DateFormat('yyyy-MM-dd').format(_dob!),
            },
          );
      if (!res.isSuccessful) throw ApiException(res.message ?? 'Could not save family member');
      ref.invalidate(familyMembersProvider);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) acToast(context, e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _delete() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete family member?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    final router = GoRouter.of(context);
    try {
      final res = await ref.read(apiClientProvider).post(ApiEndpoints.deleteFamilyMember, auth: true, data: {'id': '${widget.member!['id']}'});
      if (!res.isSuccessful) throw ApiException(res.message ?? 'Could not delete this family member');
      if (!mounted) return;
      ref.invalidate(familyMembersProvider);
      // Leave the form and the deleted member's page.
      router.pop();
      if (router.canPop()) router.pop();
    } catch (e) {
      if (mounted) acToast(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AcScreen(
      title: _isNew ? 'Add member' : 'Edit member',
      bottom: DsButton(_isNew ? 'Save member' : 'Update member', loading: _loading, onPressed: _save),
      children: [
        const DsLabel('Details', top: 4),
        DsGroup(children: [
          DsFieldRow('First name', controller: _fName, hint: 'Required', textCapitalization: TextCapitalization.words),
          DsFieldRow('Last name', controller: _lName, hint: 'Required', textCapitalization: TextCapitalization.words),
          Stack(alignment: Alignment.centerRight, children: [
            DsFieldRow('Mobile', controller: _phone, hint: 'Required', keyboardType: TextInputType.phone, maxLength: 10),
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: TextButton(onPressed: _editCode, child: Text(_isdCode, semanticsLabel: 'Country code $_isdCode', style: TextStyle(color: AppColors.textMuted, fontSize: 13))),
            ),
          ]),
          acValueRow('Date of birth', _dob == null ? 'Required' : DateFormat('d MMM yyyy').format(_dob!), onTap: _pickDob),
        ]),
        const DsLabel('Relation'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final r in kFamilyRelations) DsChoice(label: r, selected: _relation == r, onTap: () => setState(() => _relation = r)),
        ]),
        const DsLabel('Gender'),
        AcSegmented(segments: const {'Female': 'Female', 'Male': 'Male', 'Other': 'Other'}, value: _gender, onChanged: (v) => setState(() => _gender = v)),
        if (!_isNew) ...[
          const SizedBox(height: 18),
          AcActionCard('Delete member', danger: true, onTap: _delete),
        ],
      ],
    );
  }
}
