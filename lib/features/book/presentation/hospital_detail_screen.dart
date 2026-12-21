import 'package:medislashapk/core/files/share_origin.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/api/website_api.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_icons.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/shared/utils/search_match.dart';
import 'package:medislashapk/features/book/data/book_providers.dart';
import 'package:medislashapk/features/book/data/doctor_catalog_logic.dart';
import 'package:medislashapk/features/book/data/hospital_display_title.dart';
import 'package:medislashapk/features/book/data/hospital_place.dart';
import 'package:medislashapk/features/book/presentation/doctor_cards.dart';
import 'package:medislashapk/features/book/presentation/doctor_comparison.dart';
import 'package:medislashapk/features/book/presentation/doctor_list_view.dart';
import 'package:medislashapk/features/book/presentation/hospital_screens.dart' show AmbulanceCard;
import 'package:medislashapk/features/home/presentation/widgets/home_design.dart' show TopHospitals;
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/care_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/shared/widgets/design/proto_icons.dart';
import 'package:medislashapk/shared/widgets/design/overlap_profile.dart';
import 'package:medislashapk/shared/widgets/design/savings_panel.dart';
import 'package:medislashapk/shared/widgets/network_media_image.dart';

final clinicTestimonialsProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String>((
      ref,
      clinicId,
    ) async {
      if (clinicId.isEmpty) return const [];
      try {
        final list = await WebsiteApi.getList(
          ref,
          ApiEndpoints.getTestimonials,
          query: {'clinic_id': clinicId},
        );
        return list.where((item) {
          final title = item['title']?.toString().trim() ?? '';
          final desc = item['description']?.toString().trim() ?? '';
          return title.isNotEmpty || desc.isNotEmpty;
        }).toList();
      } catch (_) {
        return const [];
      }
    });

/// Mirrors website `parseOpeningHours`.
Map<String, String>? parseOpeningHours(dynamic raw) {
  if (raw == null) return null;
  dynamic value = raw;
  for (var i = 0; i < 6; i++) {
    if (value is String) {
      final trim = value.trim();
      if (trim.isEmpty) return null;
      try {
        value = jsonDecode(trim);
      } catch (_) {
        return _parseOpeningHoursText(trim);
      }
    } else if (value is Map) {
      return _cleanDayMap(Map<String, dynamic>.from(value));
    } else {
      return null;
    }
  }
  return null;
}

const _openingDays = [
  'monday',
  'tuesday',
  'wednesday',
  'thursday',
  'friday',
  'saturday',
  'sunday',
];

Map<String, String>? _cleanDayMap(Map<String, dynamic> map) {
  final out = <String, String>{};
  for (final day in _openingDays) {
    final hours = map[day];
    if (hours == null) continue;
    final s = hours.toString().trim();
    if (s.isEmpty || s == 'eeee') continue;
    out[day] = s;
  }
  return out.isEmpty ? null : out;
}

Map<String, String>? _parseOpeningHoursText(String s) {
  const aliases = {
    'mon': 'monday',
    'monday': 'monday',
    'tue': 'tuesday',
    'tues': 'tuesday',
    'tuesday': 'tuesday',
    'wed': 'wednesday',
    'wednesday': 'wednesday',
    'thu': 'thursday',
    'thur': 'thursday',
    'thurs': 'thursday',
    'thursday': 'thursday',
    'fri': 'friday',
    'friday': 'friday',
    'sat': 'saturday',
    'saturday': 'saturday',
    'sun': 'sunday',
    'sunday': 'sunday',
  };
  final out = <String, String>{};
  for (final part
      in s.split(RegExp(r'\s*;\s*')).where((e) => e.trim().isNotEmpty)) {
    final m = RegExp(r'^([a-zA-Z]+)\s*:\s*(.+)$').firstMatch(part.trim());
    if (m == null) continue;
    final day = aliases[m.group(1)!.toLowerCase()];
    if (day == null) continue;
    final hours = m.group(2)!.trim();
    if (hours.isNotEmpty && hours != 'eeee') out[day] = hours;
  }
  return out.isEmpty ? null : out;
}

bool _ambulanceEnabled(Map<String, dynamic> clinic) {
  final value = clinic['ambulance_btn_enable'];
  return value == true || value == 1 || value == '1' || value == 'true';
}

Future<void> _openUrl(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

List<String> _clinicImages(Map<String, dynamic> clinic) {
  final raw = clinic['clinic_images'];
  if (raw is! List) return const [];
  return [
    for (final item in raw)
      if (item is Map)
        resolveMediaUrl(
          (item['image'] ?? item['url'] ?? item['path'])?.toString(),
        )
      else if (item != null)
        resolveMediaUrl(item.toString()),
  ].where((e) => e.isNotEmpty).toList();
}

List<Map<String, dynamic>> _insuranceList(Map<String, dynamic> clinic) {
  final raw = clinic['insurance_companies_detail'];
  if (raw is! List) return const [];
  return [
    for (final item in raw)
      if (item is Map<String, dynamic>)
        item
      else if (item is Map)
        Map<String, dynamic>.from(item),
  ];
}

String _formatDayLabel(String key) {
  if (key.isEmpty) return key;
  return '${key[0].toUpperCase()}${key.substring(1)}';
}

String _text(dynamic v) {
  final t = '${v ?? ''}'.trim();
  return t == 'null' ? '' : t;
}

bool _stopBooking(Map<String, dynamic> clinic) => const ['1', 'true'].contains('${clinic['stop_booking']}');

/// "04067199999" → "040 6719 9999".
String _phoneLabel(String raw) {
  final d = raw.replaceAll(RegExp(r'\s+'), '');
  if (RegExp(r'^0\d{10}$').hasMatch(d)) return '${d.substring(0, 3)} ${d.substring(3, 7)} ${d.substring(7)}';
  if (RegExp(r'^\d{10}$').hasMatch(d)) return '${d.substring(0, 5)} ${d.substring(5)}';
  return raw;
}

String _websiteUrl(Map<String, dynamic> clinic, String fallbackId) =>
    'https://medislash.in/hospital/${Uri.encodeComponent(hospitalBranchDisplayTitle(clinic))}/${_text(clinic['slug']).isEmpty ? fallbackId : _text(clinic['slug'])}';

Map<String, int> _departments(List<Map<String, dynamic>> doctors) {
  final counts = <String, int>{};
  for (final d in doctors) {
    final name = _text(d['department_name']);
    if (name.isNotEmpty) counts[name] = (counts[name] ?? 0) + 1;
  }
  final entries = counts.entries.toList()..sort((a, b) => b.value != a.value ? b.value.compareTo(a.value) : a.key.compareTo(b.key));
  return Map.fromEntries(entries);
}

IconData _departmentIcon(String name) {
  final n = name.toLowerCase();
  if (n.contains('onco')) return Icons.workspace_premium_outlined;
  if (n.contains('ortho')) return Icons.accessibility_new_rounded;
  if (n.contains('uro') && !n.contains('neuro')) return Icons.water_drop_outlined;
  if (n.contains('ent') && n.length <= 4 || n.contains('ear')) return Icons.hearing_outlined;
  if (n.contains('cardi') || n.contains('heart')) return Icons.favorite_border_rounded;
  if (n.contains('neuro') || n.contains('psych')) return Icons.psychology_outlined;
  if (n.contains('gyn') || n.contains('obstet') || n.contains('paed') || n.contains('pedia')) return Icons.child_care_outlined;
  if (n.contains('ophthal') || n.contains('eye')) return Icons.visibility_outlined;
  if (n.contains('pulmo') || n.contains('lung')) return Icons.air_rounded;
  if (n.contains('dent')) return Icons.sentiment_satisfied_alt_outlined;
  if (n.contains('gastro')) return Icons.restaurant_outlined;
  return Icons.medical_services_outlined;
}

void _openDoctors(BuildContext context, String hospitalId, [String? department, String query = '']) {
  final args = [
    if (department != null) 'department=${Uri.encodeQueryComponent(department)}',
    if (query.trim().isNotEmpty) 'q=${Uri.encodeQueryComponent(query.trim())}',
  ];
  context.push('/hospital-doctors/$hospitalId${args.isEmpty ? '' : '?${args.join('&')}'}');
}

/// Doctors whose name, department or speciality fits the search [q].
List<Map<String, dynamic>> _doctorHits(List<Map<String, dynamic>> doctors, String q) =>
    [for (final d in doctors) if (searchHit(q, _doctorParts(d))) d];

List<Object?> _doctorParts(Map<String, dynamic> d) =>
    [d['name'], d['doctor_name'], d['f_name'], d['l_name'], d['department_name'], d['specialization'], d['designation']];


final class HospitalDetailScreen extends ConsumerStatefulWidget {
  const HospitalDetailScreen({super.key, required this.hospitalId, this.query = ''});
  final String hospitalId;

  /// The search that led here: matching doctors are shown first.
  final String query;

  @override
  ConsumerState<HospitalDetailScreen> createState() => _HospitalDetailScreenState();
}

final class _HospitalDetailScreenState extends ConsumerState<HospitalDetailScreen> {
  void _back() => context.canPop() ? context.pop() : context.go(RoutePaths.home);

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(clinicDetailProvider(widget.hospitalId));
    void refresh() {
      ref.invalidate(clinicDetailProvider(widget.hospitalId));
      ref.invalidate(clinicDoctorsProvider(widget.hospitalId));
    }

    final clinic = detail.valueOrNull;
    if (clinic == null || clinic.isEmpty || clinic['id'] == null) {
      return DsScreen(title: 'Hospital', onBack: _back, children: [
        if (detail.isLoading)
          const ListShimmerLoader(shrinkWrap: true)
        else if (detail.hasError)
          ErrorStateView(message: '${detail.error}', onRetry: refresh)
        else
          const EmptyStateView(title: 'Hospital not found', icon: Icons.search_off),
      ]);
    }

    final title = hospitalCardTitle(clinic);
    final place = hospitalPlace(clinic);
    final city = _text(clinic['city_title']);
    final doctorsAsync = ref.watch(clinicDoctorsProvider(widget.hospitalId));
    final doctors = doctorsAsync.valueOrNull ?? const <Map<String, dynamic>>[];
    final senior = [...doctors]..sort((a, b) => doctorExperienceYears(b).compareTo(doctorExperienceYears(a)));
    final departments = _departments(doctors);
    final hits = widget.query.trim().isEmpty ? const <Map<String, dynamic>>[] : _doctorHits(doctors, widget.query);
    final testimonials = ref.watch(clinicTestimonialsProvider(_text(clinic['id']))).valueOrNull ?? const <Map<String, dynamic>>[];
    final imageUrl = entityImageUrl(clinic);
    final address = _text(clinic['address']);
    final description = _text(clinic['description']);
    final openingHours = parseOpeningHours(clinic['opening_hours']);
    final images = _clinicImages(clinic);
    final photos = {if (images.isNotEmpty && imageUrl.isNotEmpty) imageUrl, ...images}.toList();
    final insurance = _insuranceList(clinic);
    final stopped = _stopBooking(clinic);
    final orgSlug = _text(clinic['organisation_slug']);
    final lat = clinic['latitude'];
    final lng = clinic['longitude'];
    final hasLocation = _text(lat).isNotEmpty && _text(lng).isNotEmpty;
    final ambulance = _ambulanceEnabled(clinic) ? _text(clinic['ambulance_number']) : '';
    final phone = _text(clinic['phone']);
    final savings = hospitalSavings(clinic);
    final tiers = [
      if (savings.opd > 0) (savings.opd, 'OPD'),
      if (savings.labs > 0) (savings.labs, 'lab tests'),
      if (savings.admission > 0) (savings.admission, 'admission'),
    ];
    final clinics = ref.watch(clinicsProvider).valueOrNull ?? const <Map<String, dynamic>>[];
    final nearby = _nearby(clinic, clinics);

    void directions() => _openUrl(hasLocation
        ? 'https://www.google.com/maps?q=$lat,$lng'
        : 'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent('$title $address')}');
    void call() => _openUrl('tel:$phone');
    final contacts = <(IconData, String, String, VoidCallback)>[
      if (_text(clinic['phone_second']).isNotEmpty) (AppIcons.phone, _phoneLabel(_text(clinic['phone_second'])), 'Second number', () => _openUrl('tel:${_text(clinic['phone_second'])}')),
      if (_text(clinic['whatsapp']).isNotEmpty) (AppIcons.chat, _phoneLabel(_text(clinic['whatsapp'])), 'WhatsApp', () => _openUrl('https://wa.me/${_text(clinic['whatsapp']).replaceAll(RegExp(r'[^0-9+]'), '')}')),
      if (_text(clinic['email']).isNotEmpty) (Icons.mail_outline_rounded, _text(clinic['email']), 'Email', () => _openUrl('mailto:${_text(clinic['email'])}')),
    ];
    final canBook = doctors.isNotEmpty && !stopped;

    return Scaffold(
      backgroundColor: AppColors.background,
      bottomNavigationBar: phone.isEmpty && !canBook
          ? null
          : DsBottomArea(
              child: Row(children: [
                if (phone.isNotEmpty)
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: call,
                      style: FilledButton.styleFrom(backgroundColor: AppColors.secondaryTint, foregroundColor: AppColors.success, minimumSize: const Size(48, 52), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17))),
                      icon: AcIcon(AcIcons.phone, size: 19, color: AppColors.success),
                      label: const Text('Call', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                    ),
                  ),
                if (phone.isNotEmpty && canBook) const SizedBox(width: 9),
                if (canBook) Expanded(flex: 3, child: DsButton('Consult now', arrow: false, onPressed: () => _openDoctors(context, widget.hospitalId))),
              ]),
            ),
      body: OverlapProfile(
        title: title,
        header: PhotoHero(imageUrl: imageUrl, title: title, place: [place, city].where((e) => e.isNotEmpty).toSet().join(', '), pill: hospitalNabh(clinic) ? 'NABH accredited' : null),
        headerHeight: photoHeroHeight(context),
        onBack: _back,
        actions: [OverlapButton(tooltip: 'Share', icon: Icons.ios_share_rounded, onPressed: () => Share.share('$title\n${_websiteUrl(clinic, widget.hospitalId)}', sharePositionOrigin: shareOrigin(context)))],
        onRefresh: () async => refresh(),
        slivers: [
          overlapBox(
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, 28),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (stopped) ...[const _PausedNote(), const SizedBox(height: 12)],
                    Row(children: [
                      for (final (i, a) in <(IconData, String, bool, VoidCallback)>[
                        if (phone.isNotEmpty) (AppIcons.phone, 'Call', false, call),
                        if (hasLocation || address.isNotEmpty) (Icons.directions_outlined, 'Directions', true, directions),
                        if (doctors.isNotEmpty) (AppIcons.doctor, '${doctors.length} doctor${doctors.length == 1 ? '' : 's'}', false, () => _openDoctors(context, widget.hospitalId)),
                      ].indexed) ...[
                        if (i > 0) const SizedBox(width: 9),
                        Expanded(child: _QuickAction(icon: a.$1, label: a.$2, green: a.$3, onTap: a.$4)),
                      ],
                    ]),
                    if (tiers.isNotEmpty) ...[const SizedBox(height: 12), SavingsHighlight(tiers: tiers)],
                    if (hits.isNotEmpty) ...[
                      PartTitle('Best in “${widget.query.trim()}”', action: hits.length > 8 ? 'All ${hits.length}' : null, onAction: () => _openDoctors(context, widget.hospitalId, null, widget.query), top: 14),
                      _DoctorRail(doctors: hits.take(8).toList()),
                    ],
                    if (departments.isNotEmpty) ...[
                      PartTitle('Specialities', action: departments.length > 4 ? 'See all' : null, onAction: () => _allDepartments(departments), top: 14),
                      _Specialities(departments: departments.entries.take(4).toList(), onTap: (d) => _openDoctors(context, widget.hospitalId, d)),
                      const SizedBox(height: 2),
                    ] else if (doctorsAsync.isLoading)
                      const Padding(padding: EdgeInsets.only(top: 16), child: LinearProgressIndicator()),
                    if (address.isNotEmpty)
                      DsListRow(leading: const QuietTile(AppIcons.location), title: _street(address) ?? (place.isEmpty ? 'Address' : place), subtitle: _shortAddress(address, place), divider: false, onTap: directions),
                    if (senior.isNotEmpty) ...[
                      PartTitle(senior.length > 1 ? 'Senior doctors' : 'Doctor', action: 'All ${doctors.length}', onAction: () => _openDoctors(context, widget.hospitalId), top: 12),
                      _DoctorRail(doctors: senior.take(8).toList()),
                    ] else if (doctorsAsync.hasError) ...[
                      const SizedBox(height: 12),
                      ErrorStateView(message: '${doctorsAsync.error}', onRetry: () => ref.invalidate(clinicDoctorsProvider(widget.hospitalId))),
                    ] else if (doctorsAsync.hasValue)
                      Padding(padding: const EdgeInsets.only(top: 12), child: Text('No doctors listed yet', style: TextStyle(color: AppColors.textMuted, fontSize: 13))),
                    if (description.length > 10) ...[
                      const PartTitle('About', top: 14),
                      Text(description, style: TextStyle(color: AppColors.textMuted, fontSize: 13, height: 1.45)),
                    ],
                    if (hasLocation || address.isNotEmpty) ...[
                      const PartTitle('Location', top: 16),
                      MapPreview(onTap: directions, icon: AppIcons.hospital, lat: lat, lng: lng, query: address.isEmpty ? '' : '$title, $address'),
                      if (address.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10, bottom: 4), child: Text(address, style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, height: 1.45))),
                    ],
                    if (phone.isNotEmpty) DsListRow(leading: const QuietTile(AppIcons.phone), title: _phoneLabel(phone), subtitle: 'Hospital front desk', onTap: call),
                    for (final c in contacts) DsListRow(leading: QuietTile(c.$1), title: c.$2, subtitle: c.$3, onTap: c.$4),
                    if (orgSlug.isNotEmpty && _text(clinic['organisation_id']).isNotEmpty)
                      DsListRow(leading: const QuietTile(Icons.hub_outlined, green: true), title: 'More locations in this hospital network', subtitle: _text(clinic['organisation_name']), onTap: () => context.push('/hospitals/org/$orgSlug${widget.query.trim().isEmpty ? '' : '?q=${Uri.encodeQueryComponent(widget.query.trim())}'}')),
                    if (photos.isNotEmpty) ...[
                      const PartTitle('Photos'),
                      SizedBox(
                        height: 94,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: photos.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 9),
                          itemBuilder: (_, i) => ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: NetworkMediaImage(url: photos[i], width: 140, height: 94, fit: BoxFit.cover, placeholderIcon: Icons.image_outlined, memCacheWidth: 460),
                          ),
                        ),
                      ),
                    ],
                    if (openingHours != null && openingHours.isNotEmpty) ...[
                      const PartTitle('Opening hours'),
                      DsSummary([for (final e in openingHours.entries) (_formatDayLabel(e.key), e.value)]),
                    ],
                    if (insurance.isNotEmpty) ...[const PartTitle('Accepted insurance'), _Insurance(insurance)],
                    if (testimonials.isNotEmpty) ...[const PartTitle('Patient stories'), for (final t in testimonials.take(8)) _Story(t)],
                    const SizedBox(height: 16),
                    AmbulanceCard(
                      title: 'Call ambulance',
                      subtitle: 'Emergency support',
                      onTap: ambulance.isNotEmpty ? () => _openUrl('tel:$ambulance') : () => context.push(RoutePaths.ambulance),
                    ),
                  ]),
                )
          ),
          if (nearby.isNotEmpty) overlapBox(Padding(padding: const EdgeInsets.only(bottom: 12), child: TopHospitals(title: 'More hospitals nearby', items: nearby))),
        ],
      ),
    );
  }

  void _allDepartments(Map<String, int> departments) => showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (ctx) => ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.75),
          child: ListView(shrinkWrap: true, padding: EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, 16 + MediaQuery.viewPaddingOf(ctx).bottom), children: [
            DsGroup(children: [
              for (final e in departments.entries)
                DsRow(
                  icon: _departmentIcon(e.key),
                  title: e.key,
                  subtitle: '${e.value} doctor${e.value == 1 ? '' : 's'}',
                  onTap: () {
                    Navigator.pop(ctx);
                    _openDoctors(context, widget.hospitalId, e.key);
                  },
                ),
            ]),
          ]),
        ),
      );
}

/// Other hospitals of the city, closest first.
List<Map<String, dynamic>> _nearby(Map<String, dynamic> clinic, List<Map<String, dynamic>> all) {
  double? n(dynamic v) => double.tryParse('$v');
  final lat = n(clinic['latitude']), lng = n(clinic['longitude']);
  if (lat == null || lng == null) return const [];
  double far(Map<String, dynamic> c) {
    final a = n(c['latitude']), b = n(c['longitude']);
    if (a == null || b == null) return double.infinity;
    return (a - lat) * (a - lat) + (b - lng) * (b - lng);
  }

  final others = [for (final c in all) if ('${c['id']}' != '${clinic['id']}' && '${c['city_id']}' == '${clinic['city_id']}' && far(c).isFinite) c];
  others.sort((a, b) => far(a).compareTo(far(b)));
  return others.take(8).toList();
}

List<String> _parts(String address) => address.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

/// The road named in the address, when there is one.
String? _street(String address) => _parts(address).where((p) => p.length < 34 && RegExp(r'\b(road|rd)\b\.?$', caseSensitive: false).hasMatch(p)).firstOrNull;

String _shortAddress(String address, String place) {
  final first = _parts(address).firstOrNull ?? '';
  return {first, place}.where((e) => e.isNotEmpty).join(', ');
}

final class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.label, required this.green, required this.onTap});

  final IconData icon;
  final String label;
  final bool green;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(17),
        child: InkWell(
          borderRadius: BorderRadius.circular(17),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
            child: Column(children: [
              dsGlyph(icon, size: 20, color: green ? AppColors.success : AppColors.primary),
              const SizedBox(height: 5),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textPrimary, fontSize: 12.5, fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
      );
}

final class _Specialities extends StatelessWidget {
  const _Specialities({required this.departments, required this.onTap});

  final List<MapEntry<String, int>> departments;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    Widget cell(int i) {
      if (i >= departments.length) return const SizedBox.shrink();
      final e = departments[i];
      final green = i == 1 || i == 2;
      return Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: AppColors.border)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onTap(e.key),
          child: Padding(
            padding: const EdgeInsets.all(11),
            child: Row(children: [
              DsIconTile(_departmentIcon(e.key), tone: green ? DsTone.green : DsTone.blue, size: 40),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.key, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textPrimary, fontSize: 13, fontWeight: FontWeight.w800)),
                  Text('${e.value} doctor${e.value == 1 ? '' : 's'}', style: TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
                ]),
              ),
            ]),
          ),
        ),
      );
    }

    return Column(children: [
      for (var i = 0; i < departments.length; i += 2)
        Padding(
          padding: const EdgeInsets.only(bottom: 9),
          child: Row(children: [Expanded(child: cell(i)), const SizedBox(width: 9), Expanded(child: cell(i + 1))]),
        ),
    ]);
  }
}

final class _DoctorRail extends StatelessWidget {
  const _DoctorRail({required this.doctors});

  final List<Map<String, dynamic>> doctors;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2).scale(1);
    return SizedBox(
      height: 248 + (scale - 1) * 90,
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(bottom: 4),
          itemCount: doctors.length,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (context, i) => _RailDoctor(doctor: doctors[i]),
        ),
      ),
    );
  }
}

final class _RailDoctor extends StatelessWidget {
  const _RailDoctor({required this.doctor});

  final Map<String, dynamic> doctor;

  @override
  Widget build(BuildContext context) {
    final years = doctorExperienceYears(doctor);
    final fee = doctorOpdFee(doctor);
    final pct = doctorOpdDiscountPercent(doctor);
    return SizedBox(
      width: 171,
      child: DsCard(
        radius: 22,
        onTap: () => openDoctor(context, doctor),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(17),
              child: SizedBox(height: 142, child: NetworkMediaImage(url: entityImageUrl(doctor), fit: BoxFit.cover, alignment: Alignment.topCenter, placeholderIcon: Icons.person_outline, backgroundColor: AppColors.primaryTint, memCacheWidth: 480)),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 9, 10, 9),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(doctorDisplayName(doctor), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textPrimary, fontSize: 13.5, fontWeight: FontWeight.w700)),
                Text(['${doctor['department_name'] ?? ''}', if (years > 0) '$years yrs'].where((e) => e.isNotEmpty).join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
                const Spacer(),
                Divider(color: AppColors.border),
                const SizedBox(height: 6),
                Row(children: [
                  Expanded(
                    child: fee <= 0
                        ? Text('Fee as per hospital', maxLines: 2, style: TextStyle(color: AppColors.textMuted, fontSize: 11))
                        : FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text.rich(TextSpan(children: [
                              TextSpan(text: inr(doctorDiscountedOpdFee(doctor)), style: TextStyle(color: AppColors.textPrimary, fontSize: 19, fontWeight: FontWeight.w800)),
                              if (pct > 0) const TextSpan(text: '  '),
                              if (pct > 0) TextSpan(text: inr(fee), style: TextStyle(color: AppColors.textMuted, fontSize: 11, decoration: TextDecoration.lineThrough)),
                            ])),
                          ),
                  ),
                  const SizedBox(width: 4),
                  const ArrowDot(size: 29),
                ]),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

final class _PausedNote extends StatelessWidget {
  const _PausedNote();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: AppColors.primaryTint, borderRadius: BorderRadius.circular(18)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_outline_rounded, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Appointments paused', style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700, fontSize: 14)),
              const SizedBox(height: 3),
              Text('This hospital is not accepting new bookings right now. You can still view doctors and contact the hospital.', style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, height: 1.35)),
            ]),
          ),
        ]),
      );
}

final class _Insurance extends StatelessWidget {
  const _Insurance(this.items);

  final List<Map<String, dynamic>> items;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final width = (box.maxWidth - 18) / 3;
        return Wrap(spacing: 9, runSpacing: 9, children: [
          for (final ins in items)
            Container(
              width: width,
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(color: AppColors.surfaceSubtle, borderRadius: BorderRadius.circular(16)),
              child: Column(children: [
                if (resolveMediaUrl(_text(ins['logo'])).isNotEmpty)
                  NetworkMediaImage(url: resolveMediaUrl(_text(ins['logo'])), height: 32, fit: BoxFit.contain, backgroundColor: Colors.transparent, placeholderIcon: Icons.shield_outlined)
                else
                  Icon(Icons.shield_outlined, size: 28, color: AppColors.textMuted),
                const SizedBox(height: 5),
                Text(_text(ins['title']), textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textPrimary, fontSize: 10.5, fontWeight: FontWeight.w600)),
              ]),
            ),
        ]);
      });
}

final class _Story extends StatelessWidget {
  const _Story(this.item);

  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final name = _text(item['title']);
    final body = _text(item['description']);
    final rating = double.tryParse(_text(item['rating'])) ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: DsCard(
        radius: 18,
        padding: const EdgeInsets.all(14),
        child: SizedBox(
          width: double.infinity,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (name.isNotEmpty) Text(name, style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700, fontSize: 13.5)),
            if (rating > 0)
              Semantics(
                label: '${rating.round()} out of 5',
                child: Row(children: [for (var i = 0; i < 5; i++) Icon(i < rating.round() ? Icons.star_rounded : Icons.star_outline_rounded, size: 14, color: AppColors.warning)]),
              ),
            if (body.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 5), child: Text(body, style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, height: 1.45))),
          ]),
        ),
      ),
    );
  }
}

/// Every doctor of one hospital, with department and specialisation filters.
final class HospitalDoctorsScreen extends ConsumerStatefulWidget {
  const HospitalDoctorsScreen({super.key, required this.hospitalId, this.department, this.query = ''});

  final String hospitalId;
  final String? department;

  /// The search that led here: matching doctors come first.
  final String query;

  @override
  ConsumerState<HospitalDoctorsScreen> createState() => _HospitalDoctorsScreenState();
}

final class _HospitalDoctorsScreenState extends ConsumerState<HospitalDoctorsScreen> {
  late String? _deptFilter = widget.department;
  String? _specFilter;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(clinicDoctorsProvider(widget.hospitalId));
    final clinic = ref.watch(clinicDetailProvider(widget.hospitalId)).valueOrNull;
    final docs = async.valueOrNull ?? const <Map<String, dynamic>>[];
    List<String> unique(String key) => (docs.map((d) => _text(d[key])).where((e) => e.isNotEmpty).toSet().toList())..sort();
    final departments = unique('department_name');
    final specialisations = unique('specialization');
    final filtered = matchesFirst([
      for (final d in docs)
        if ((_deptFilter == null || _text(d['department_name']) == _deptFilter) && (_specFilter == null || _text(d['specialization']) == _specFilter)) d,
    ], widget.query, _doctorParts);
    final comparing = ref.watch(doctorComparisonProvider).isNotEmpty;
    final layout = ref.watch(doctorLayoutProvider);

    return DsScreen(
      title: clinic == null || clinic.isEmpty ? 'Doctors' : hospitalCardTitle(clinic),
      onBack: () => context.canPop() ? context.pop() : context.go(RoutePaths.hospitals),
      onRefresh: () async => ref.invalidate(clinicDoctorsProvider(widget.hospitalId)),
      body: Stack(children: [
        Positioned.fill(
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 6, AppSpacing.screen, 8),
                sliver: SliverList.list(children: [
                  if (departments.isNotEmpty || specialisations.isNotEmpty)
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      if (departments.isNotEmpty) _FilterChipDropdown(label: 'Department', value: _deptFilter, options: departments, onChanged: (v) => setState(() => _deptFilter = v)),
                      if (specialisations.isNotEmpty) _FilterChipDropdown(label: 'Specialization', value: _specFilter, options: specialisations, onChanged: (v) => setState(() => _specFilter = v)),
                      if (_deptFilter != null || _specFilter != null)
                        TextButton(
                          onPressed: () => setState(() {
                            _deptFilter = null;
                            _specFilter = null;
                          }),
                          child: const Text('Clear filters'),
                        ),
                    ]),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(child: Text(async.hasValue ? '${filtered.length} doctor${filtered.length == 1 ? '' : 's'}' : '', style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, fontWeight: FontWeight.w600))),
                    DoctorLayoutSwitch(layout: layout, onChanged: ref.read(doctorLayoutProvider.notifier).set),
                  ]),
                  const SizedBox(height: 8),
                  if (async.isLoading && docs.isEmpty) const ListShimmerLoader(shrinkWrap: true),
                  if (async.hasError && docs.isEmpty) ErrorStateView(message: '${async.error}', onRetry: () => ref.invalidate(clinicDoctorsProvider(widget.hospitalId))),
                  if (async.hasValue && filtered.isEmpty) const EmptyStateView(title: 'No doctors listed yet'),
                ]),
              ),
              SliverDoctors(doctors: filtered),
              SliverToBoxAdapter(child: SizedBox(height: comparing ? 96 : 24)),
            ],
          ),
        ),
        const Positioned(left: 0, right: 0, bottom: 0, child: CompareBar()),
      ]),
    );
  }
}

final class _FilterChipDropdown extends StatelessWidget {
  const _FilterChipDropdown({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final String? value;
  final List<String> options;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String?>(
      onSelected: onChanged,
      itemBuilder: (context) => [
        PopupMenuItem(value: null, child: Text('All $label')),
        for (final o in options) PopupMenuItem(value: o, child: Text(o)),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: value == null
              ? AppColors.surface
              : AppColors.primary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(
            color: value == null
                ? AppColors.border
                : AppColors.primary.withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              value ?? label,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
                color: value == null
                    ? AppColors.textMuted
                    : AppColors.primaryBlue,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.expand_more,
              size: 16,
              color: value == null
                  ? AppColors.textMuted
                  : AppColors.primaryBlue,
            ),
          ],
        ),
      ),
    );
  }
}

