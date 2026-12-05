import 'package:flutter/cupertino.dart' show CupertinoSwitch;
import 'package:flutter/material.dart';

import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/book/data/doctor_catalog_logic.dart';
import 'package:medislashapk/features/book/presentation/department_catalog_screens.dart' show departmentShortName;
import 'package:medislashapk/shared/widgets/design/ds_screen.dart' show DsSegmented;
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds.dart';
import 'package:medislashapk/shared/widgets/network_media_image.dart';

typedef DoctorFilterResult = ({DoctorCatalogFilters filters, String sortKey});

Future<DoctorFilterResult?> showDoctorFilters(
  BuildContext context, {
  required DoctorCatalogFilters initial,
  required List<Map<String, dynamic>> departments,
  required List<Map<String, dynamic>> doctors,
  required String sortKey,
}) =>
    showModalBottomSheet<DoctorFilterResult>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      showDragHandle: false,
      backgroundColor: AppColors.listBackground,
      builder: (_) => _FiltersSheet(initial: initial, departments: departments, doctors: doctors, sortKey: sortKey),
    );

const _experienceSteps = <(String, int?)>[('Any', null), ('5+ yrs', 5), ('10+ yrs', 10), ('20+ yrs', 20)];

/// How many doctors fall in each fee band; bands within the limit are filled.
final class _FeeSpread extends StatelessWidget {
  const _FeeSpread({required this.doctors, required this.maxFee, required this.upTo});

  final List<Map<String, dynamic>> doctors;
  final double maxFee;
  final double upTo;

  @override
  Widget build(BuildContext context) {
    const bands = 18;
    // Most fees are low, so the axis stops at the 95th percentile.
    final fees = [for (final d in doctors) if (doctorOpdFee(d) > 0) doctorOpdFee(d)]..sort();
    if (fees.length < 5) return const SizedBox.shrink();
    final top = fees[(fees.length * 0.95).floor().clamp(0, fees.length - 1)];
    final counts = List<int>.filled(bands, 0);
    for (final f in fees) {
      counts[(f / top * bands).floor().clamp(0, bands - 1)]++;
    }
    final most = counts.reduce((a, b) => a > b ? a : b);
    return ExcludeSemantics(
      child: SizedBox(
        height: 46,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var i = 0; i < bands; i++)
            Expanded(
              child: Container(
                height: 4 + 42 * counts[i] / most,
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                decoration: BoxDecoration(color: (i + 0.5) / bands * top <= upTo ? AppColors.secondary : AppColors.border, borderRadius: BorderRadius.circular(3)),
              ),
            ),
        ]),
      ),
    );
  }
}

final class _FiltersSheet extends StatefulWidget {
  const _FiltersSheet({required this.initial, required this.departments, required this.doctors, required this.sortKey});

  final DoctorCatalogFilters initial;
  final List<Map<String, dynamic>> departments;
  final List<Map<String, dynamic>> doctors;
  final String sortKey;

  @override
  State<_FiltersSheet> createState() => _FiltersSheetState();
}

final class _FiltersSheetState extends State<_FiltersSheet> {
  late DoctorCatalogFilters _draft = widget.initial;
  late String _sort = widget.sortKey;
  bool _allDepartments = false;
  late final double _maxFee = doctorFeeBounds(widget.doctors).max.clamp(100, 100000).toDouble();
  late final List<Map<String, dynamic>> _departments = _ranked();

  /// Departments that actually have doctors here, busiest first.
  List<Map<String, dynamic>> _ranked() {
    final counts = <String, int>{};
    for (final d in widget.doctors) {
      final id = '${d['department'] ?? d['department_id'] ?? ''}';
      counts[id] = (counts[id] ?? 0) + 1;
    }
    final list = [...widget.departments];
    list.sort((a, b) => (counts['${b['id']}'] ?? 0).compareTo(counts['${a['id']}'] ?? 0));
    return list;
  }

  int get _matches => filterAndSortDoctors(doctors: widget.doctors, query: '', filters: _draft, sortKey: _sort).length;

  void _set(DoctorCatalogFilters next) => setState(() => _draft = next);

  List<String> _flip(List<String> list, String value) => list.contains(value) ? list.where((e) => e != value).toList() : [...list, value];

  DoctorCatalogFilters _rebuild({double? priceMax, int? experienceMin}) => DoctorCatalogFilters(
        departmentIds: _draft.departmentIds,
        specializations: _draft.specializations,
        appointmentTypes: _draft.appointmentTypes,
        priceMin: _draft.priceMin,
        priceMax: priceMax,
        experienceMin: experienceMin,
        experienceMax: _draft.experienceMax,
        minRating: _draft.minRating,
        availableOnly: _draft.availableOnly,
        discountOnly: _draft.discountOnly,
        monToSat: _draft.monToSat,
      );

  Widget _title(String text, {String? trailing, VoidCallback? onTrailing}) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 16, 0, 7),
        child: Row(children: [
          Expanded(child: Semantics(header: true, child: Text(text, style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, fontWeight: FontWeight.w600)))),
          if (trailing != null)
            InkWell(onTap: onTrailing, child: Padding(padding: const EdgeInsets.all(6), child: Text(trailing, style: TextStyle(color: AppColors.primary, fontSize: 13, fontWeight: FontWeight.w700)))),
        ]),
      );

  /// [speciality] tiles carry a round picture and turn green when chosen; visit types turn blue.
  Widget _tile({required bool on, required String label, required Widget art, required VoidCallback onTap, bool speciality = false}) {
    final accent = speciality ? AppColors.success : AppColors.action;
    return Semantics(
      button: true,
      selected: on,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          height: speciality ? 87 : 70,
          padding: EdgeInsets.fromLTRB(3, speciality ? 5 : 11, 3, 0),
          decoration: BoxDecoration(
            color: on ? (speciality ? AppColors.secondaryTint : AppColors.primaryTint) : AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: on ? accent : Colors.transparent, width: 2),
          ),
          child: Column(children: [
            SizedBox(height: speciality ? 52 : 24, child: Center(child: art)),
            SizedBox(height: speciality ? 4 : 5),
            Text(label, maxLines: 1, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: TextStyle(color: on ? (speciality ? AppColors.success : AppColors.primary) : AppColors.textPrimary, fontSize: speciality ? 11 : 12, height: 1.3, fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
    );
  }

  Widget _grid(List<Widget> tiles) => LayoutBuilder(
        builder: (_, c) => Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [for (final t in tiles) SizedBox(width: (c.maxWidth - 24.5) / 4, child: t)],
        ),
      );

  Widget _switchRow(String label, bool value, ValueChanged<bool> onChanged) => MergeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(children: [
            Expanded(child: Text(label, style: TextStyle(color: AppColors.textPrimary, fontSize: 15, fontWeight: FontWeight.w600))),
            CupertinoSwitch(value: value, activeTrackColor: AppColors.successButton, onChanged: onChanged),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final visible = _allDepartments
        ? _departments
        : [
            ..._departments.take(8),
            ..._departments.skip(8).where((d) => _draft.departmentIds.contains('${d['id']}')),
          ];
    final fee = (_draft.priceMax ?? _maxFee).clamp(0, _maxFee).toDouble();
    final matches = _matches;
    const typeIcons = {'1': Icons.local_hospital_outlined, '2': Icons.videocam_outlined, '3': Icons.emergency_outlined, '4': Icons.home_outlined};
    const typeNames = {'1': 'Hospital', '2': 'Video', '3': 'Emergency', '4': 'Home'};
    final specs = uniqueDoctorSpecializations(widget.doctors);

    return FractionallySizedBox(
      heightFactor: 0.94,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 10, 8, 4),
          child: Row(children: [
            SizedBox(
              width: 80,
              child: TextButton(
                onPressed: () => setState(() {
                  _draft = const DoctorCatalogFilters();
                  _sort = 'experience-desc';
                }),
                child: const Text('Reset'),
              ),
            ),
            Expanded(child: Text('Filters', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textPrimary, fontSize: 17, fontWeight: FontWeight.w700))),
            SizedBox(width: 80, child: TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))),
          ]),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            children: [
              _title('Visit type'),
              _grid([
                for (final t in doctorAppointmentTypeOptions)
                  _tile(
                    on: _draft.appointmentTypes.contains(t.$1),
                    label: typeNames[t.$1] ?? t.$2,
                    art: Icon(typeIcons[t.$1], color: _draft.appointmentTypes.contains(t.$1) ? AppColors.primary : AppColors.textPrimary, size: 24),
                    onTap: () => _set(_draft.copyWith(appointmentTypes: _flip(_draft.appointmentTypes, t.$1))),
                  ),
              ]),
              if (_departments.isNotEmpty) ...[
                _title('Speciality'),
                _grid([
                  for (final d in visible)
                    _tile(
                      on: _draft.departmentIds.contains('${d['id']}'),
                      label: departmentShortName(entityTitle(d)),
                      speciality: true,
                      art: ClipRRect(
                        borderRadius: BorderRadius.circular(26),
                        child: SizedBox(width: 52, height: 52, child: NetworkMediaImage(url: entityImageUrl(d), fit: BoxFit.cover, placeholderIcon: Icons.medical_services_outlined, backgroundColor: AppColors.surfaceSubtle, memCacheWidth: 160)),
                      ),
                      onTap: () => _set(_draft.copyWith(departmentIds: _flip(_draft.departmentIds, '${d['id']}'))),
                    ),
                ]),
                if (_departments.length > 8)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => setState(() => _allDepartments = !_allDepartments),
                      child: Text(_allDepartments ? 'Show less' : 'All departments', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                    ),
                  ),
              ],
              _title('Consultation fee'),
              DsCard(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text('Up to ₹${fee.round()}', style: TextStyle(color: AppColors.textPrimary, fontSize: 14, fontWeight: FontWeight.w700))),
                    Text('OPD', style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
                  ]),
                  _FeeSpread(doctors: widget.doctors, maxFee: _maxFee, upTo: fee),
                  Slider(
                    value: fee,
                    max: _maxFee,
                    onChanged: (v) => _set(_rebuild(priceMax: v >= _maxFee ? null : (v / 50).round() * 50.0, experienceMin: _draft.experienceMin)),
                  ),
                ]),
              ),
              _title('Experience'),
              DsSegmented<int>(
                segments: {for (final e in _experienceSteps) e.$2 ?? 0: e.$1.replaceAll(' yrs', '')},
                value: _draft.experienceMin ?? 0,
                onChanged: (v) => _set(_rebuild(priceMax: _draft.priceMax, experienceMin: v == 0 ? null : v)),
              ),
              _title('Quick toggles'),
              DsCard(
                child: Column(children: [
                  _switchRow('Discounted fees only', _draft.discountOnly, (v) => _set(_draft.copyWith(discountOnly: v))),
                  Divider(color: AppColors.border),
                  _switchRow('Taking bookings', _draft.availableOnly, (v) => _set(_draft.copyWith(availableOnly: v))),
                ]),
              ),
              if (specs.isNotEmpty) ...[
                const SizedBox(height: 12),
                DsCard(
                  child: ExpansionTile(
                    shape: const Border(),
                    title: Text(_draft.specializations.isEmpty ? 'Specialisations' : 'Specialisations (${_draft.specializations.length})', style: const TextStyle(fontSize: 14)),
                    childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    children: [
                      Wrap(spacing: 8, runSpacing: 4, children: [
                        for (final s in specs.take(80))
                          FilterChip(label: Text(s, style: const TextStyle(fontSize: 12)), selected: _draft.specializations.contains(s), onSelected: (_) => _set(_draft.copyWith(specializations: _flip(_draft.specializations, s)))),
                      ]),
                    ],
                  ),
                ),
              ],
              _title('Sort by'),
              DsCard(
                child: Column(children: [
                  for (final (i, o) in doctorSortOptions.indexed) ...[
                    if (i > 0) Divider(color: AppColors.border),
                    ListTile(
                      dense: true,
                      selected: _sort == o.$1,
                      title: Text(o.$2.replaceFirstMapped(RegExp(r' \((.*)\)$'), (m) => ', ${m[1]!.toLowerCase()}'), style: TextStyle(color: AppColors.textPrimary, fontSize: 15, fontWeight: FontWeight.w600)),
                      trailing: _sort == o.$1 ? Icon(Icons.check_rounded, color: AppColors.primary) : null,
                      onTap: () => setState(() => _sort = o.$1),
                    ),
                  ],
                ]),
              ),
            ],
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(color: AppColors.surface, border: Border(top: BorderSide(color: AppColors.border))),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  onPressed: () => Navigator.pop(context, (filters: _draft, sortKey: _sort)),
                  child: Text(matches == 1 ? 'Show 1 doctor' : 'Show $matches doctors'),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
