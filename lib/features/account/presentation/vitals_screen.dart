import 'package:medislashapk/core/files/share_origin.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/account/presentation/account_screens.dart';
import 'package:medislashapk/features/account/presentation/account_ui.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/shared/widgets/family_member_booking_picker.dart';

typedef VitalsQuery = ({String memberId, String type, String start, String end});

/// Readings of one type, newest first. Empty dates mean "all".
final familyVitalsProvider = FutureProvider.family<List<Map<String, dynamic>>, VitalsQuery>((ref, q) async {
  final res = await ref.read(apiClientProvider).get(
        ApiEndpoints.getVitalsByFamilyMemberType,
        query: {
          'family_member_id': q.memberId,
          'type': q.type,
          if (q.start.isNotEmpty) 'start_date': q.start,
          if (q.end.isNotEmpty) 'end_date': q.end,
        },
        auth: true,
      );
  return res.listData;
});

/// API type, chip label, segment label.
const vitalTypes = <(String, String, String)>[
  ('Blood Pressure', 'Blood pressure', 'BP'),
  ('Sugar', 'Sugar', 'Sugar'),
  ('Weight', 'Weight', 'Weight'),
  ('SpO2', 'SpO2', 'SpO2'),
  ('Temperature', 'Temperature', 'Temp'),
];

/// One reading as text, with the number used for charts and comparisons.
({String text, String note, double level, double? second})? vitalReading(String type, Map<String, dynamic> row) {
  double? n(String key) => double.tryParse(acText(row[key]));
  String t(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
  switch (type) {
    case 'Blood Pressure':
      final s = n('bp_systolic'), d = n('bp_diastolic');
      if (s == null && d == null) return null;
      return (text: '${s == null ? '-' : t(s)}/${d == null ? '-' : t(d)}', note: '', level: s ?? d!, second: d);
    case 'Sugar':
      final f = n('sugar_fasting'), r = n('sugar_random');
      if (f == null && r == null) return null;
      if (f != null && r != null) return (text: '${t(f)} / ${t(r)}', note: 'Fasting / random', level: f, second: r);
      return (text: t(f ?? r!), note: f != null ? 'Fasting' : 'Random', level: f ?? r!, second: null);
    default:
      final (key, unit) = switch (type) { 'Weight' => ('weight', ' kg'), 'SpO2' => ('spo2', '%'), _ => ('temperature', '°') };
      final v = n(key);
      return v == null ? null : (text: '${t(v)}$unit', note: '', level: v, second: null);
  }
}

String _day(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

/// Website-aligned vitals, one type at a time.
final class VitalsHubScreen extends ConsumerStatefulWidget {
  const VitalsHubScreen({super.key, this.initialType, this.initialMemberId});

  /// Website deep paths map to these labels: Blood Pressure, Sugar, Weight, Temperature, SpO2.
  final String? initialType;
  final String? initialMemberId;

  @override
  ConsumerState<VitalsHubScreen> createState() => _VitalsHubScreenState();
}

final class _VitalsHubScreenState extends ConsumerState<VitalsHubScreen> {
  String? _memberId;
  late String _type;
  late DateTime _start;
  late DateTime _end;
  bool _customRange = false;
  bool _showAll = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _end = DateTime(now.year, now.month, now.day);
    _start = DateTime(_end.year, _end.month - 3, _end.day);
    _memberId = widget.initialMemberId;
    final initial = widget.initialType?.trim();
    _type = vitalTypes.any((t) => t.$1 == initial) ? initial! : vitalTypes.first.$1;
  }

  Future<void> _pickRange() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: DateTimeRange(start: _start, end: _end),
    );
    if (range != null && mounted) {
      setState(() {
        _start = range.start;
        _end = range.end;
        _customRange = true;
      });
    }
  }

  Future<void> _pickMember(List<Map<String, dynamic>> members) async {
    final picked = await acChoose(
      context,
      title: 'Family member',
      options: {for (final m in members) '${m['id']}': familyMemberName(m)},
      selected: _memberId,
    );
    if (picked != null && mounted) setState(() => _memberId = picked);
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authStateProvider);
    if (!auth.isLoggedIn) return const AcLoginRequired(title: 'Vitals', redirect: RoutePaths.vitals);

    final members = ref.watch(familyMembersProvider);
    return members.when(
      loading: () => const AcScreen(title: 'Vitals', body: LoadingView()),
      error: (e, _) => AcScreen(title: 'Vitals', body: ErrorStateView(message: e.toString(), onRetry: () => ref.invalidate(familyMembersProvider))),
      data: (list) {
        if (list.isEmpty) {
          return AcScreen(
            title: 'Vitals',
            body: EmptyStateView(
              title: 'You have not added any family members',
              subtitle: 'Readings are saved for a family member.',
              icon: Icons.group_add_outlined,
              actionLabel: 'Add family member',
              onAction: () => context.push('/family-member/new'),
            ),
          );
        }
        final member = list.firstWhere((m) => '${m['id']}' == _memberId, orElse: () => list.first);
        _memberId = '${member['id']}';
        return _content(list, member);
      },
    );
  }

  Widget _content(List<Map<String, dynamic>> list, Map<String, dynamic> member) {
    final query = (memberId: '${member['id']}', type: _type, start: _day(_start), end: _day(_end));
    final history = ref.watch(familyVitalsProvider(query));
    final label = vitalTypes.firstWhere((t) => t.$1 == _type).$2;
    final first = acText(member['f_name']).isEmpty ? 'Member' : acText(member['f_name']);

    return AcScreen(
      title: 'Vitals',
      actions: [if (list.length > 1) AcHeaderAction(first, onTap: () => _pickMember(list))],
      onRefresh: () async => ref.invalidate(familyVitalsProvider),
      bottom: DsButton(
        'Add reading',
        onPressed: () => context.push('${RoutePaths.vitalsNew}?member=${member['id']}&type=${Uri.encodeComponent(_type)}'),
      ),
      children: [
        SizedBox(
          height: 40 * MediaQuery.textScalerOf(context).scale(1),
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final t in vitalTypes)
                Padding(
                  padding: const EdgeInsets.only(right: 9),
                  child: Center(child: DsChoice(label: t.$2, selected: _type == t.$1, onTap: () => setState(() => _type = t.$1))),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ...history.when(
          loading: () => const [SizedBox(height: 260, child: LoadingView())],
          error: (e, _) => [SizedBox(height: 360, child: ErrorStateView(message: e.toString(), onRetry: () => ref.invalidate(familyVitalsProvider(query))))],
          data: (rows) {
            final readings = [
              for (final row in rows)
                if (vitalReading(_type, row) case final r?) (row: row, r: r),
            ];
            return [
              _LatestCard(
                caption: list.length > 1 ? 'Latest · ${familyMemberName(member)}' : 'Latest',
                value: readings.isEmpty ? null : readings.first.r.text,
                tag: readings.isEmpty ? null : _recorded(readings.first.row, readings.first.r.note),
                levels: [for (final e in readings.take(6).toList().reversed) e.r.level],
              ),
              for (final (i, e) in readings.indexed.skip(1).take(_showAll ? readings.length : 2))
                DsListRow(
                  leading: acListTile(AcIcons.pulse, i),
                  title: e.r.text,
                  subtitle: [acShortDate(e.row['date'], pattern: 'd MMMM'), e.r.note].where((s) => s.isNotEmpty).join(' · '),
                ),
              if (readings.length > 3)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => setState(() => _showAll = !_showAll),
                    child: Text(_showAll ? 'Show fewer' : 'Show all ${readings.length} readings'),
                  ),
                ),
              if (readings.length > 1) ...[
                DsLabel(_customRange ? 'Selected dates' : 'Last three months'),
                DsStats(_summary([for (final e in readings) e.r])),
              ],
              const DsLabel('Use this data'),
              DsGroup(children: [
                if (readings.isNotEmpty)
                  acRow(AcIcons.share, 0, 'Share with a doctor', subtitle: 'Send as a summary', onTap: () {
                    Share.share([
                      '$label readings for ${familyMemberName(member)}',
                      for (final e in readings)
                        '${acText(e.row['date'])} ${acText(e.row['time'])}: ${e.r.text}${e.r.note.isEmpty ? '' : ' (${e.r.note})'}',
                    ].join('\n'), sharePositionOrigin: shareOrigin(context));
                  }),
                acRow(AcIcons.steth, 1, 'Consult about my readings', subtitle: 'Find a doctor', onTap: () => context.go(RoutePaths.doctors)),
                acRow(AcIcons.calendar, 0, 'Dates', subtitle: '${DateFormat('d MMM y').format(_start)} to ${DateFormat('d MMM y').format(_end)}', onTap: _pickRange),
              ]),
              const DsFootnote('Readings are not medical advice.'),
            ];
          },
        ),
      ],
    );
  }

  String _recorded(Map<String, dynamic> row, String note) {
    final d = acDate(row['date']);
    final now = DateTime.now();
    final when = d == null
        ? 'Recorded'
        : DateUtils.isSameDay(d, now)
            ? 'Recorded today'
            : 'Recorded ${acShortDate(row['date'])}';
    return note.isEmpty ? when : '$when · $note';
  }

  /// Average, lowest and highest of the readings shown.
  List<(String, String)> _summary(List<({String text, String note, double level, double? second})> readings) {
    final sorted = [...readings]..sort((a, b) => a.level.compareTo(b.level));
    String t(double v) => v.round().toString();
    final mean = readings.map((r) => r.level).reduce((a, b) => a + b) / readings.length;
    final String average;
    if (_type == 'Blood Pressure') {
      final lows = [for (final r in readings) ?r.second];
      average = lows.isEmpty ? t(mean) : '${t(mean)}/${t(lows.reduce((a, b) => a + b) / lows.length)}';
    } else {
      final exact = (mean * 10).round() / 10;
      final number = exact == exact.roundToDouble() ? exact.toStringAsFixed(0) : exact.toStringAsFixed(1);
      average = switch (_type) { 'Weight' => '$number kg', 'SpO2' => '$number%', 'Temperature' => '$number°', _ => number };
    }
    // A fasting/random pair is compared on its fasting value.
    return [(average, 'average'), (sorted.first.text, 'lowest'), (sorted.last.text, 'highest')];
  }
}

final class _LatestCard extends StatelessWidget {
  const _LatestCard({required this.caption, required this.value, required this.tag, required this.levels});

  final String caption;
  final String? value;
  final String? tag;

  /// Oldest first.
  final List<double> levels;

  @override
  Widget build(BuildContext context) {
    final low = levels.isEmpty ? 0.0 : levels.reduce(math.min);
    final high = levels.isEmpty ? 0.0 : levels.reduce(math.max);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: dsPale,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(caption, style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
        if (value == null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('No readings in these dates', style: TextStyle(color: AppColors.textPrimary, fontSize: 16, fontWeight: FontWeight.w700)),
          )
        else ...[
          FittedBox(fit: BoxFit.scaleDown, child: Text(value!, style: TextStyle(color: AppColors.textPrimary, fontSize: 40, height: 1.25, fontWeight: FontWeight.w700, letterSpacing: -0.8))),
          DsTag(tag!),
          const SizedBox(height: 14),
          ExcludeSemantics(
            child: SizedBox(
              height: 100,
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                // Keeps the bars one width when there are fewer than six readings.
                for (var slot = 0; slot < 6; slot++) ...[
                  if (slot > 0) const SizedBox(width: 9),
                  Expanded(
                    child: slot >= levels.length
                        ? const SizedBox.shrink()
                        : Container(
                            height: 100 * (high == low ? 0.72 : 0.55 + 0.45 * (levels[slot] - low) / (high - low)),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(9),
                              color: slot.isEven
                                  ? Color(AppColors.dark ? 0xFF2D5478 : 0xFFCDE9FB)
                                  : Color(AppColors.dark ? 0xFF2A5F50 : 0xFFCFF0D8),
                              gradient: slot == levels.length - 1
                                  ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2A7AC0), Color(0xFF47B995)])
                                  : null,
                            ),
                          ),
                  ),
                ],
              ]),
            ),
          ),
        ],
      ]),
    );
  }
}

/// New reading for one family member.
final class NewVitalScreen extends ConsumerStatefulWidget {
  const NewVitalScreen({super.key, this.memberId, this.initialType});

  final String? memberId;
  final String? initialType;

  @override
  ConsumerState<NewVitalScreen> createState() => _NewVitalScreenState();
}

final class _NewVitalScreenState extends ConsumerState<NewVitalScreen> {
  final _systolic = TextEditingController();
  final _diastolic = TextEditingController();
  final _value = TextEditingController();
  final _fasting = TextEditingController();
  final _random = TextEditingController();
  late String _type;
  String? _memberId;
  DateTime _date = DateTime.now();
  TimeOfDay _time = TimeOfDay.now();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _type = vitalTypes.any((t) => t.$1 == widget.initialType) ? widget.initialType! : vitalTypes.first.$1;
    _memberId = widget.memberId;
  }

  @override
  void dispose() {
    _systolic.dispose();
    _diastolic.dispose();
    _value.dispose();
    _fasting.dispose();
    _random.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2020), lastDate: DateTime.now());
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked != null && mounted) setState(() => _time = picked);
  }

  Future<void> _save(Map<String, dynamic> member) async {
    final user = ref.read(authStateProvider).user;
    if (user == null) return;
    String text(TextEditingController c) => c.text.trim();
    final filled = switch (_type) {
      'Blood Pressure' => text(_systolic).isNotEmpty && text(_diastolic).isNotEmpty,
      'Sugar' => text(_fasting).isNotEmpty || text(_random).isNotEmpty,
      _ => text(_value).isNotEmpty,
    };
    if (!filled) return acToast(context, 'Enter the reading');

    final payload = <String, dynamic>{
      'user_id': user.id,
      'family_member_id': member['id'],
      'type': _type,
      'date': _day(_date),
      'time': '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}',
    };
    switch (_type) {
      case 'Blood Pressure':
        payload['bp_systolic'] = text(_systolic);
        payload['bp_diastolic'] = text(_diastolic);
      case 'Sugar':
        payload['sugar_fasting'] = text(_fasting);
        payload['sugar_random'] = text(_random);
      case 'Weight':
        payload['weight'] = text(_value);
      case 'Temperature':
        payload['temperature'] = text(_value);
      case 'SpO2':
        payload['spo2'] = text(_value);
    }

    setState(() => _saving = true);
    try {
      final res = await ref.read(apiClientProvider).post(ApiEndpoints.addVitals, auth: true, data: payload);
      if (!res.isSuccessful) throw ApiException(res.message ?? 'Could not save vital');
      ref.invalidate(familyVitalsProvider);
      ref.invalidate(vitalsProvider);
      if (!mounted) return;
      acToast(context, 'Vital saved');
      context.pop();
    } catch (e) {
      if (mounted) acToast(context, e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  DsFieldRow _number(String label, TextEditingController c, {String? hint}) =>
      DsFieldRow(label, key: ValueKey(label), controller: c, hint: hint, keyboardType: const TextInputType.numberWithOptions(decimal: true));

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(authStateProvider).isLoggedIn) return const AcLoginRequired(title: 'New reading', redirect: RoutePaths.vitals);
    final members = ref.watch(familyMembersProvider);
    return members.when(
      loading: () => const AcScreen(title: 'New reading', body: LoadingView()),
      error: (e, _) => AcScreen(title: 'New reading', body: ErrorStateView(message: e.toString(), onRetry: () => ref.invalidate(familyMembersProvider))),
      data: (list) {
        if (list.isEmpty) {
          return AcScreen(
            title: 'New reading',
            body: EmptyStateView(title: 'Add a family member first', icon: Icons.group_add_outlined, actionLabel: 'Add family member', onAction: () => context.push('/family-member/new')),
          );
        }
        final member = list.firstWhere((m) => '${m['id']}' == _memberId, orElse: () => list.first);
        return AcScreen(
          title: 'New reading',
          bottom: DsButton('Save reading', loading: _saving, onPressed: () => _save(member)),
          children: [
            AcSegmented(segments: {for (final t in vitalTypes) t.$1: t.$3}, value: _type, onChanged: (v) {
              _value.clear();
              setState(() => _type = v);
            }),
            const SizedBox(height: 12),
            DsGroup(children: [
              if (_type == 'Blood Pressure') ...[
                _number('Systolic', _systolic, hint: 'mmHg'),
                _number('Diastolic', _diastolic, hint: 'mmHg'),
              ] else if (_type == 'Sugar') ...[
                _number('Fasting', _fasting, hint: 'mg/dL'),
                _number('Random', _random, hint: 'mg/dL'),
              ] else
                _number(
                  switch (_type) { 'Weight' => 'Weight', 'SpO2' => 'SpO2', _ => 'Temperature' },
                  _value,
                  hint: switch (_type) { 'Weight' => 'kg', 'SpO2' => '%', _ => '°C' },
                ),
              acValueRow('Date', DateFormat('d MMM yyyy').format(_date), onTap: _pickDate, chevron: false),
              acValueRow('Time', _time.format(context), onTap: _pickTime, chevron: false),
            ]),
            if (list.length > 1) ...[
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () async {
                    final picked = await acChoose(context, title: 'Family member', options: {for (final m in list) '${m['id']}': familyMemberName(m)}, selected: '${member['id']}');
                    if (picked != null && mounted) setState(() => _memberId = picked);
                  },
                  child: Text('For ${familyMemberName(member)} · Change'),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
