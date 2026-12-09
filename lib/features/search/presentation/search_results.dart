import 'package:flutter/material.dart';

import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/book/data/doctor_catalog_logic.dart';
import 'package:medislashapk/features/book/data/hospital_display_title.dart';
import 'package:medislashapk/features/book/presentation/doctor_cards.dart' show DoctorPhoto;
import 'package:medislashapk/features/labs/data/lab_catalog_logic.dart';
import 'package:medislashapk/shared/widgets/design/ds.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';

double _num(dynamic v) => double.tryParse(v?.toString() ?? '') ?? 0;

/// The neighbourhood: a published area, else the address part just before the city.
String _shortArea(Map<String, dynamic> row) {
  for (final key in ['locality_name', 'area', 'locality']) {
    final v = row[key] is Map ? (row[key] as Map)['name'] : row[key];
    final t = v?.toString().trim() ?? '';
    if (t.isNotEmpty && t != 'null') return t;
  }
  final city = (row['city_title'] ?? row['city_name'])?.toString().trim().toLowerCase() ?? '';
  final parts = [for (final p in (row['address']?.toString() ?? '').split(',')) p.trim()];
  final at = parts.indexWhere((p) => city.isNotEmpty && p.toLowerCase().startsWith(city));
  if (at > 0 && parts[at - 1].length <= 32) return parts[at - 1];
  return row['city_title']?.toString() ?? '';
}

/// The neighbourhood of a result row (area, or the address part before the city).
String searchResultArea(Map<String, dynamic> row) => _shortArea(row);

/// One hospital that has doctors for a search.
typedef HospitalGroup = ({Map<String, dynamic> clinic, int doctors, double? fromFee, String place});

/// Hospitals that have doctors for this search, most doctors first: "Apollo · 6 doctors · from ₹500".
List<HospitalGroup> hospitalGroupsForDoctors(List<Map<String, dynamic>> doctors) {
  final groups = <String, List<Map<String, dynamic>>>{};
  for (final d in doctors) {
    final id = '${d['clinic_id'] ?? ''}'.trim();
    if (id.isEmpty || id == 'null') continue;
    groups.putIfAbsent(id, () => []).add(d);
  }
  final out = <HospitalGroup>[];
  for (final e in groups.entries) {
    final first = e.value.first;
    final title = doctorClinicTitle(first) ?? '';
    if (title.isEmpty) continue;
    final fees = [for (final d in e.value) doctorDiscountedOpdFee(d)].where((f) => f > 0);
    out.add((
      clinic: {'id': e.key, 'clinic_id': e.key, 'title': title, 'display_title': title},
      doctors: e.value.length,
      fromFee: fees.isEmpty ? null : fees.reduce((a, b) => a < b ? a : b),
      place: _shortArea(first),
    ));
  }
  out.sort((a, b) => b.doctors.compareTo(a.doctors));
  return out;
}

final class SearchChips extends StatelessWidget {
  const SearchChips({super.key, required this.labels, required this.onTap});

  final List<String> labels;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 10,
        children: [for (final l in labels) DsChoice(label: l, selected: false, onTap: () => onTap(l))],
      );
}

/// Pale box explaining what the search understood.
final class SearchNotice extends StatelessWidget {
  const SearchNotice(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 8, bottom: 2),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: BoxDecoration(color: Color.alphaBlend(AppColors.primary.withValues(alpha: 0.05), AppColors.primaryTint), borderRadius: BorderRadius.circular(20)),
          child: Text(text, style: TextStyle(color: AppColors.textPrimary, fontSize: 13, height: 1.4)),
        ),
      );
}

/// Result count with the sort menu.
final class SearchSortLine extends StatelessWidget {
  const SearchSortLine({super.key, required this.count, required this.sortKey, required this.onSort});

  final int count;
  final String? sortKey;
  final ValueChanged<String> onSort;

  @override
  Widget build(BuildContext context) {
    var current = 'Nearest first';
    for (final o in doctorSortOptions) {
      if (o.$1 == sortKey) current = o.$2;
    }
    return Row(
      children: [
        Text('$count doctors', style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, fontWeight: FontWeight.w600)),
        const SizedBox(width: 12),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: PopupMenuButton<String>(
              tooltip: 'Sort doctors',
              initialValue: sortKey,
              onSelected: onSort,
              itemBuilder: (_) => [for (final o in doctorSortOptions) PopupMenuItem(value: o.$1, child: Text(o.$2))],
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.swap_vert_rounded, size: 17, color: AppColors.primary),
                  const SizedBox(width: 4),
                  Flexible(child: Text(current, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.primary, fontSize: 12.5, fontWeight: FontWeight.w700))),
                ]),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Compact doctor result: photo, speciality and place, experience and fee.
final class SearchDoctorRow extends StatelessWidget {
  const SearchDoctorRow({super.key, required this.doctor, required this.onTap, this.trailing, this.distance});

  final Map<String, dynamic> doctor;
  final VoidCallback onTap;
  final Widget? trailing;
  final String? distance;

  @override
  Widget build(BuildContext context) {
    final name = [doctor['f_name'], doctor['l_name']].where((e) => (e?.toString().trim() ?? '').isNotEmpty).join(' ').trim();
    final locality = doctor['locality_name']?.toString().trim() ?? '';
    final place = locality.isNotEmpty ? locality : (doctorClinicTitle(doctor) ?? doctor['city_title']?.toString() ?? '');
    final speciality = (doctor['department_name'] ?? doctor['specialization'])?.toString() ?? '';
    final years = doctorExperienceYears(doctor);
    final fee = doctorOpdFee(doctor);
    final off = doctorOpdDiscountPercent(doctor);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(17),
              child: SizedBox(width: 64, height: 72, child: DoctorPhoto(doctor: doctor, cacheWidth: 220)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textPrimary, fontSize: 15.5, fontWeight: FontWeight.w700, letterSpacing: -0.25)),
                  Text([speciality, place].where((e) => e.isNotEmpty).join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
                  const SizedBox(height: 3),
                  Text.rich(
                    TextSpan(children: [
                      if (years > 0) ...[
                        WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Container(width: 7, height: 7, margin: const EdgeInsets.only(right: 6), decoration: BoxDecoration(color: AppColors.secondary, shape: BoxShape.circle)),
                        ),
                        TextSpan(text: '$years yrs  ·  '),
                      ],
                      if (fee <= 0)
                        const TextSpan(text: 'Fee as per hospital')
                      else ...[
                        if (off > 0) TextSpan(text: '₹${fee.round()} ', style: TextStyle(color: AppColors.textMuted, decoration: TextDecoration.lineThrough)),
                        TextSpan(text: '₹${doctorDiscountedOpdFee(doctor).round()}', style: TextStyle(color: AppColors.success, fontWeight: FontWeight.w700)),
                      ],
                    ]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: AppColors.textPrimary, fontSize: 12.5),
                  ),
                  if (distance != null) Text(distance!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.primary, fontSize: 12, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            trailing ?? Icon(Icons.arrow_forward_rounded, size: 17, color: AppColors.disabled),
          ],
        ),
      ),
    );
  }
}

/// Hospital or lab result inside a group.
final class SearchPlaceRow extends StatelessWidget {
  const SearchPlaceRow._({required this.icon, required this.title, required this.subtitle, required this.green, required this.onTap});

  factory SearchPlaceRow.hospital(Map<String, dynamic> c, {required VoidCallback onTap, bool green = false, String? distance}) {
    final off = _num(c['opd_discount_percent']);
    final area = distance ?? _shortArea(c);
    return SearchPlaceRow._(
      icon: Icons.local_hospital_outlined,
      title: hospitalBranchDisplayTitle(c),
      subtitle: [if (off > 0) '${formatPercent(off)}% off OPD', area].where((e) => e.isNotEmpty).join(' · '),
      green: green,
      onTap: onTap,
    );
  }

  factory SearchPlaceRow.custom({required String title, required String subtitle, required VoidCallback onTap, bool green = false}) =>
      SearchPlaceRow._(icon: Icons.local_hospital_outlined, title: title, subtitle: subtitle, green: green, onTap: onTap);

  factory SearchPlaceRow.lab(Map<String, dynamic> c, {required VoidCallback onTap, bool green = false}) {
    final organisation = labOrganisationName(c);
    return SearchPlaceRow._(
      icon: Icons.science_outlined,
      title: organisation.isEmpty ? labCentreName(c) : diagnosticLabDisplayTitle(c),
      subtitle: _shortArea(c),
      green: green,
      onTap: onTap,
    );
  }

  final IconData icon;
  final String title;
  final String subtitle;
  final bool green;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => DsRow(
        icon: icon,
        tone: green ? DsTone.green : DsTone.blue,
        title: title,
        subtitle: subtitle.isEmpty ? null : subtitle,
        onTap: onTap,
      );
}
