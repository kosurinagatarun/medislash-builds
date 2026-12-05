import 'dart:ui' show ImageFilter;
import 'dart:convert';

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:medislashapk/features/book/presentation/doctor_cards.dart' show DoctorPhoto;
import 'package:medislashapk/features/book/data/doctor_week.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/core/location/selected_city_provider.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/book/data/doctor_rating_display.dart';
import 'package:medislashapk/features/book/data/hospital_fee.dart';

/// Website `DoctorComparison`: compare up to 4 doctors of one department side by side.
const kMaxComparedDoctors = 4;
const _storageKey = 'medislash_doctor_comparison_data';

/// Only the fields the comparison table reads, so the saved list stays small.
const _keptKeys = [
  'id',
  'user_id',
  'slug',
  'f_name',
  'l_name',
  'image',
  'department_name',
  'specialization',
  'ex_year',
  'total_appointment_done',
  'average_rating',
  'number_of_reviews',
  'opd_fee',
  'opd_discount_percent',
  'clinic_appointment',
  'video_appointment',
  'video_fee',
  'video_consultation_discount_percent',
  'emergency_appointment',
  'emg_fee',
  'emergency_discount_percent',
  'stop_booking',
  'clinic_title',
];

String _comparisonId(Map<String, dynamic> doctor) =>
    '${doctor['user_id'] ?? doctor['id'] ?? ''}';

final class DoctorComparisonNotifier extends StateNotifier<List<Map<String, dynamic>>> {
  DoctorComparisonNotifier() : super(const []) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      final saved = [
        for (final row in decoded)
          if (row is Map) Map<String, dynamic>.from(row),
      ];
      // Keep anything added before the saved list finished loading.
      if (mounted && state.isEmpty) state = saved.take(kMaxComparedDoctors).toList();
    } catch (_) {
      // A broken saved list must never block the doctors screen.
    }
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (state.isEmpty) {
        await prefs.remove(_storageKey);
      } else {
        await prefs.setString(_storageKey, jsonEncode(state));
      }
    } catch (_) {}
  }

  bool contains(Map<String, dynamic> doctor) {
    final id = _comparisonId(doctor);
    return id.isNotEmpty && state.any((d) => _comparisonId(d) == id);
  }

  /// Returns null on success, otherwise the reason it was refused.
  String? add(Map<String, dynamic> doctor) {
    final id = _comparisonId(doctor);
    if (id.isEmpty) return 'This doctor cannot be compared';
    if (contains(doctor)) return 'Doctor already in comparison';
    if (state.length >= kMaxComparedDoctors) {
      return 'Maximum $kMaxComparedDoctors doctors can be compared';
    }
    if (state.isNotEmpty) {
      final firstDept = state.first['department_name']?.toString() ?? '';
      if ((doctor['department_name']?.toString() ?? '') != firstDept) {
        return 'You can only compare doctors from the same department ($firstDept)';
      }
    }
    state = [
      ...state,
      {
        for (final key in _keptKeys)
          if (doctor[key] != null) key: doctor[key],
      },
    ];
    _save();
    return null;
  }

  void remove(Map<String, dynamic> doctor) {
    final id = _comparisonId(doctor);
    state = [
      for (final d in state)
        if (_comparisonId(d) != id) d,
    ];
    _save();
  }

  void clear() {
    state = const [];
    _save();
  }
}

final doctorComparisonProvider =
    StateNotifierProvider<DoctorComparisonNotifier, List<Map<String, dynamic>>>(
  (ref) => DoctorComparisonNotifier(),
);

/// Puts a small compare toggle on a corner of a doctor card: top-right for list
/// cards, bottom-right for grid cards (their top-right holds the discount badge).
final class DoctorCompareOverlay extends ConsumerWidget {
  const DoctorCompareOverlay({
    super.key,
    required this.doctor,
    required this.child,
    this.inset = 6,
    this.bottom = false,
  });

  final Map<String, dynamic> doctor;
  final Widget child;
  final double inset;
  final bool bottom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(doctorComparisonProvider);
    final id = _comparisonId(doctor);
    if (id.isEmpty) return child;
    final selected = list.any((d) => _comparisonId(d) == id);

    void toggle() {
      final notifier = ref.read(doctorComparisonProvider.notifier);
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      if (selected) {
        notifier.remove(doctor);
        messenger.showSnackBar(
          const SnackBar(content: Text('Removed from comparison'), duration: Duration(seconds: 2)),
        );
        return;
      }
      final refused = notifier.add(doctor);
      final count = ref.read(doctorComparisonProvider).length;
      messenger.showSnackBar(
        SnackBar(
          content: Text(refused ?? 'Added to comparison ($count/$kMaxComparedDoctors)'),
          duration: const Duration(seconds: 3),
          action: refused == null && count > 1
              ? SnackBarAction(
                  label: 'COMPARE',
                  onPressed: () => context.push(RoutePaths.compareDoctors),
                )
              : null,
        ),
      );
    }

    return Stack(
      // Let the card keep the size its parent gives it (grid rows stretch cards).
      fit: StackFit.passthrough,
      children: [
        child,
        Positioned(
          top: bottom ? null : inset,
          bottom: bottom ? inset : null,
          right: inset,
          child: Semantics(
            button: true,
            label: selected ? 'Remove from comparison' : 'Add to comparison',
            child: Material(
              color: selected ? AppColors.primary : AppColors.surface,
              shape: CircleBorder(
                side: BorderSide(color: selected ? AppColors.primary : AppColors.border),
              ),
              elevation: 1,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: toggle,
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Icon(
                    selected ? Icons.check : Icons.compare_arrows,
                    size: 16,
                    color: selected ? AppColors.white : AppColors.primary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// "Compare (2)" button for list screens; hidden while nothing is selected.
final class DoctorCompareFab extends ConsumerWidget {
  const DoctorCompareFab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(doctorComparisonProvider).length;
    if (count == 0) return const SizedBox.shrink();
    return FloatingActionButton.extended(
      heroTag: 'doctor-compare-fab',
      onPressed: () => context.push(RoutePaths.compareDoctors),
      backgroundColor: AppColors.primary,
      foregroundColor: AppColors.white,
      icon: const Icon(Icons.compare_arrows),
      label: Text('Compare ($count/$kMaxComparedDoctors)'),
    );
  }
}

double _num(dynamic v) => double.tryParse(v?.toString() ?? '') ?? 0;

bool _flag(dynamic v) => v == 1 || v == '1' || v == true;

final class DoctorComparisonScreen extends ConsumerWidget {
  const DoctorComparisonScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doctors = ref.watch(doctorComparisonProvider);
    final notifier = ref.read(doctorComparisonProvider.notifier);

    if (doctors.isEmpty) {
      return DsScreen(
        title: 'Compare doctors',
        bottom: DsButton('Browse doctors', onPressed: () => context.go(RoutePaths.doctors)),
        body: const Align(
          alignment: Alignment(0, -0.18),
          child: SingleChildScrollView(child: _CompareEmpty()),
        ),
      );
    }

    final fees = [for (final d in doctors) _payable(d)];
    final years = [for (final d in doctors) _num(d['ex_year']).toInt()];
    final priced = [for (final f in fees) if (f != null) f];
    final lowest = priced.length > 1 ? priced.reduce(math.min) : null;
    final cheapest = lowest != null && priced.any((f) => f > lowest) ? fees.indexOf(lowest) : -1;
    final mostYears = years.reduce(math.max);
    final senior = doctors.length > 1 && years.any((y) => y < mostYears) ? years.indexOf(mostYears) : -1;

    Widget consult(int i) {
      final d = doctors[i];
      return Column(mainAxisSize: MainAxisSize.min, children: [
        Text('${_short(d)} · ${fees[i] == null ? 'at hospital' : '₹${_money(fees[i]!)}'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
        const SizedBox(height: 5),
        DsButton('Consult now', arrow: false, kind: i == cheapest ? DsButtonKind.success : DsButtonKind.primary, onPressed: _flag(d['stop_booking']) ? null : () => context.push('/book-appointment?doctorId=${doctorRouteSegment(d)}')),
      ]);
    }

    final pinned = doctors.length <= 2;

    return DsScreen(
      title: 'Compare doctors',
      actions: [TextButton(onPressed: notifier.clear, child: const Text('Clear'))],
      bottom: pinned
          ? Row(children: [
              for (var i = 0; i < doctors.length; i++) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: consult(i))],
            ])
          : null,
      body: LayoutBuilder(
        builder: (context, box) {
          const gap = 10.0;
          final inner = box.maxWidth - AppSpacing.screen * 2;
          final fit = (inner - gap * (doctors.length - 1)) / doctors.length;
          final width = doctors.length <= 2 ? (inner - gap) / 2 : math.max(fit, 148.0);
          final pair = doctors.length == 2;

          Widget row(Widget Function(int) cell) => IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < doctors.length; i++) ...[
                      if (i > 0) const SizedBox(width: gap),
                      SizedBox(width: width, child: cell(i)),
                    ],
                  ],
                ),
              );

          final total = width * doctors.length + gap * (doctors.length - 1);
          Widget divider(String label) => SizedBox(
                width: math.min(total, inner),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(children: [
                    Expanded(child: Divider(color: AppColors.border)),
                    Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Text(label, style: TextStyle(color: AppColors.textMuted, fontSize: 11.5, fontWeight: FontWeight.w700))),
                    Expanded(child: Divider(color: AppColors.border)),
                  ]),
                ),
              );

          Widget cell(Widget child, {bool best = false}) => Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: best ? AppColors.surface : AppColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: best ? AppColors.secondary : Colors.transparent, width: 1.5),
                ),
                child: Center(child: child),
              );

          Widget big(String value, String note) => Column(mainAxisSize: MainAxisSize.min, children: [
                FittedBox(child: Text(value, style: TextStyle(color: AppColors.textPrimary, fontSize: 21, fontWeight: FontWeight.w700))),
                if (note.isNotEmpty) Text(note, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
              ]);

          Widget insight(String label, String text, Color tint) => Expanded(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(16)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(label, style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
                    Text(text, style: TextStyle(color: AppColors.textPrimary, fontSize: 12.5, fontWeight: FontWeight.w700)),
                  ]),
                ),
              );

          final dearest = priced.isEmpty ? 0 : priced.reduce(math.max);
          final nextYears = years.length > 1 ? ([...years]..sort())[years.length - 2] : 0;

          final columns = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: pair ? inner : null,
                padding: pair ? const EdgeInsets.all(9) : EdgeInsets.zero,
                decoration: pair ? BoxDecoration(color: AppColors.tone(0xFFBFDDF6), borderRadius: BorderRadius.circular(24)) : null,
                child: pair
                    ? Stack(children: [
                        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          for (var i = 0; i < 2; i++) ...[if (i > 0) const SizedBox(width: 9), Expanded(child: _Header(doctor: doctors[i], onRemove: () => notifier.remove(doctors[i])))],
                        ]),
                        Positioned(
                          left: 0,
                          right: 0,
                          top: 45,
                          child: Center(
                            child: Container(
                              width: 38,
                              height: 38,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(color: AppColors.action, shape: BoxShape.circle, border: Border.all(color: AppColors.surface, width: 3)),
                              child: const Text('VS', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                            ),
                          ),
                        ),
                      ])
                    : row((i) => _Header(doctor: doctors[i], onRemove: () => notifier.remove(doctors[i]))),
              ),
              if (cheapest >= 0 || senior >= 0) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: math.min(total, inner),
                  child: IntrinsicHeight(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (cheapest >= 0) insight('Lower fee', '${_short(doctors[cheapest])} saves ₹${_money(dearest - lowest!)}', AppColors.secondaryTint),
                      if (cheapest >= 0 && senior >= 0) const SizedBox(width: gap),
                      if (senior >= 0) insight('More experience', '${_short(doctors[senior])}, ${mostYears - nextYears} years more', AppColors.primaryTint),
                    ]),
                  ),
                ),
              ],
              divider('Consultation fee'),
              row((i) {
                final d = doctors[i];
                final fee = _num(d['opd_fee']);
                final pct = _num(d['opd_discount_percent']);
                return cell(
                  fees[i] == null ? big('At hospital', 'Fee as per hospital') : big('₹${_money(fees[i]!)}', pct > 0 ? '₹${_money(fee)} · ${pct.round()}% off' : 'No discount'),
                  best: i == cheapest,
                );
              }),
              divider('Experience'),
              row((i) => cell(
                    Column(mainAxisSize: MainAxisSize.min, children: [
                      big(years[i] > 0 ? '${years[i]} yrs' : '—', ''),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(value: mostYears > 0 ? years[i] / mostYears : 0, minHeight: 4, backgroundColor: AppColors.border, color: i == senior ? AppColors.success : AppColors.action),
                      ),
                    ]),
                    best: i == senior,
                  )),
              divider('Visit days'),
              row((i) => cell(_WeekCell(doctors[i], hours: false))),
              divider('OPD hours'),
              row((i) => cell(_WeekCell(doctors[i], hours: true))),
              divider('Visit types'),
              row((i) {
                final d = doctors[i];
                final types = [('OPD', _num(d['opd_fee']) > 0 || _flag(d['opd_appointment'])), ('Video', _flag(d['video_appointment'])), ('Emergency', _flag(d['emergency_appointment']))];
                return cell(Column(mainAxisSize: MainAxisSize.min, children: [
                  for (final t in types)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(children: [
                        Expanded(child: Text(t.$1, style: TextStyle(color: AppColors.textPrimary, fontSize: 12, fontWeight: FontWeight.w600))),
                        Icon(t.$2 ? Icons.check_rounded : Icons.close_rounded, size: 15, color: t.$2 ? AppColors.success : AppColors.disabled, semanticLabel: t.$2 ? 'offered' : 'not offered'),
                      ]),
                    ),
                ]));
              }),
              divider('Qualifications'),
              row((i) {
                final q = doctors[i]['qualifications'];
                final tags = (q is List ? q.map((e) => '$e') : (q?.toString() ?? '').split(',')).map((e) => e.trim()).where((e) => e.isNotEmpty && e != 'null').take(6).toList();
                return cell(tags.isEmpty
                    ? Text('—', style: TextStyle(color: AppColors.textMuted))
                    : Wrap(spacing: 5, runSpacing: 5, alignment: WrapAlignment.center, children: [
                        for (final t in tags)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(8)),
                            child: Text(t, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textPrimary, fontSize: 10.5, fontWeight: FontWeight.w700)),
                          ),
                      ]));
              }),
              divider('Rating'),
              row((i) => cell(Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.star_rounded, size: 15, color: AppColors.warning),
                    const SizedBox(width: 3),
                    Text(doctorDisplayRating(doctors[i]).compactLabel, style: TextStyle(color: AppColors.textPrimary, fontSize: 12, fontWeight: FontWeight.w700)),
                  ]))),
              if (!pinned) ...[const SizedBox(height: 14), row(consult)],
              if (doctors.length == 1) const DsFootnote('Add one more doctor from the same department to compare.'),
            ],
          );

          return ListView(
            padding: const EdgeInsets.fromLTRB(0, 6, 0, 28),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, 10),
                child: Text('${doctors.first['department_name'] ?? ''} · ${doctors.length} of $kMaxComparedDoctors selected', style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
              ),
              SingleChildScrollView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen), child: columns),
            ],
          );
        },
      ),
    );
  }

  static String _money(num v) => v.round().toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');

  static double? _payable(Map<String, dynamic> d) {
    final fee = _num(d['opd_fee']);
    if (isHospitalTariffFee(fee)) return null;
    return fee - fee * _num(d['opd_discount_percent']) / 100;
  }

  static String _short(Map<String, dynamic> d) {
    final last = '${d['l_name'] ?? ''}'.trim();
    final first = '${d['f_name'] ?? ''}'.replaceFirst(RegExp(r'^Dr\.?\s*', caseSensitive: false), '').trim();
    return 'Dr. ${last.isNotEmpty ? last : first}';
  }
}

final class _CompareEmpty extends StatelessWidget {
  const _CompareEmpty();

  @override
  Widget build(BuildContext context) {
    const art = AssetImage('assets/design/art_ortho.webp');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 34),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          width: 150,
          height: 140,
          child: Stack(fit: StackFit.expand, children: [
            Transform.translate(
              offset: const Offset(0, 16),
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 11, sigmaY: 11),
                child: const Image(image: art, color: Color(0x332A3C5E), colorBlendMode: BlendMode.srcIn, excludeFromSemantics: true),
              ),
            ),
            const Image(image: art, excludeFromSemantics: true),
          ]),
        ),
        const SizedBox(height: 20),
        Text('Pick two doctors', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textPrimary, fontSize: 23, height: 1.15, fontWeight: FontWeight.w700, letterSpacing: -0.6)),
        const SizedBox(height: 8),
        Text('Choose up to $kMaxComparedDoctors doctors from the same department.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textMuted, fontSize: 14, height: 1.45)),
      ]),
    );
  }
}

final class _WeekCell extends ConsumerWidget {
  const _WeekCell(this.doctor, {required this.hours});

  final Map<String, dynamic> doctor;
  final bool hours;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = '${doctor['user_id'] ?? doctor['id'] ?? ''}';
    final week = ref.watch(doctorWeekProvider((doctorUserId: id, clinicId: '${doctor['clinic_id'] ?? ''}')));
    final muted = TextStyle(color: AppColors.textMuted, fontSize: 11);
    return week.when(
      loading: () => const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
      error: (_, _) => Text('Not available', style: muted),
      data: (days) {
        if (days.isEmpty) return Text('On profile', style: muted);
        if (!hours) {
          return Column(mainAxisSize: MainAxisSize.min, children: [
            FittedBox(
              child: Row(children: [
                for (final d in kWeekDays.take(6))
                  Container(
                    width: 20,
                    height: 20,
                    margin: const EdgeInsets.symmetric(horizontal: 1.5),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: days.containsKey(d) ? const Color(0xFF238866) : AppColors.border, borderRadius: BorderRadius.circular(6)),
                    child: Text(d[0], semanticsLabel: days.containsKey(d) ? d : '$d, closed', style: TextStyle(color: days.containsKey(d) ? Colors.white : AppColors.textMuted, fontSize: 10, fontWeight: FontWeight.w700)),
                  ),
              ]),
            ),
            const SizedBox(height: 4),
            Text('${days.length} day${days.length == 1 ? '' : 's'} a week', style: muted),
          ]);
        }
        final ranges = days.values.toSet();
        if (ranges.length == 1) {
          return Column(mainAxisSize: MainAxisSize.min, children: [
            Text(ranges.first, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textPrimary, fontSize: 11.5, fontWeight: FontWeight.w700)),
            Text('Every listed day', style: muted),
          ]);
        }
        return Column(mainAxisSize: MainAxisSize.min, children: [
          for (final e in days.entries.take(3)) Text('${e.key.substring(0, 3)}: ${e.value}', textAlign: TextAlign.center, style: muted),
        ]);
      },
    );
  }
}

final class _Header extends StatelessWidget {
  const _Header({required this.doctor, required this.onRemove});

  final Map<String, dynamic> doctor;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final name = '${doctor['f_name'] ?? ''} ${doctor['l_name'] ?? ''}'.trim();
    final place = doctor['clinic_title']?.toString() ?? doctor['clinic_name']?.toString() ?? '';
    return Column(children: [
      Stack(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: SizedBox(
            height: 128,
            width: double.infinity,
            child: DoctorPhoto(doctor: doctor, cacheWidth: 400),
          ),
        ),
        Positioned(
          right: 4,
          top: 4,
          child: IconButton(
            tooltip: 'Remove',
            onPressed: onRemove,
            style: IconButton.styleFrom(backgroundColor: AppColors.surface, foregroundColor: AppColors.textPrimary, minimumSize: const Size(26, 26), fixedSize: const Size(26, 26), padding: EdgeInsets.zero, shape: const CircleBorder(), visualDensity: VisualDensity.standard),
            icon: const Icon(Icons.close_rounded, size: 16),
          ),
        ),
      ]),
      const SizedBox(height: 7),
      Text(name.isEmpty ? 'Doctor' : name, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textPrimary, fontSize: 13, fontWeight: FontWeight.w700)),
      if (place.isNotEmpty) Text(place, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
    ]);
  }
}
