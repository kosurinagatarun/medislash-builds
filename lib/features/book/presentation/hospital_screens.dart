import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:medislashapk/shared/widgets/entity_widgets.dart' show NearbyFallbackNotice;
import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/api/nearby_fallback.dart';
import 'package:medislashapk/core/config/app_config.dart';
import 'package:medislashapk/core/location/selected_city_provider.dart';
import 'package:medislashapk/core/location/user_position.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_icons.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/book/data/book_providers.dart';
import 'package:medislashapk/features/book/data/group_clinics_for_display.dart';
import 'package:medislashapk/features/book/data/hospital_display_title.dart';
import 'package:medislashapk/features/book/data/hospital_place.dart';
import 'package:medislashapk/shared/utils/city_picker.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/care_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/shared/widgets/design/overlap_profile.dart';
import 'package:medislashapk/shared/widgets/design/savings_panel.dart';
import 'package:medislashapk/shared/widgets/network_media_image.dart';

export 'package:medislashapk/shared/widgets/design/overlap_profile.dart' show PhotoPill;

const _kinds = ['All', 'Multispeciality', 'Cancer care', 'Women and child'];

/// A hospital fits a chip according to the departments of its listed doctors.
bool hospitalFitsKind(String kind, Set<String> departments) {
  final all = departments.join(' ').toLowerCase();
  return switch (kind) {
    'Multispeciality' => departments.length >= 5,
    'Cancer care' => all.contains('onco'),
    'Women and child' => RegExp(r'gyn|obstet|p(a)?ediat|neonat|fertility').hasMatch(all),
    _ => true,
  };
}

/// Hospitals tab.
final class HospitalsScreen extends ConsumerStatefulWidget {
  const HospitalsScreen({super.key});

  @override
  ConsumerState<HospitalsScreen> createState() => _HospitalsScreenState();
}

final class _HospitalsScreenState extends ConsumerState<HospitalsScreen> {
  final _search = TextEditingController();
  String _query = '';

  /// Slower-settling copy of [_query] used only to ask the server for nearby results.
  String _nearbyQuery = '';
  Timer? _nearbyDebounce;

  var _kind = 'All';

  @override
  void dispose() {
    _nearbyDebounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearchChanged(String v) {
    setState(() => _query = v);
    _nearbyDebounce?.cancel();
    _nearbyDebounce = Timer(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      setState(() => _nearbyQuery = v.trim());
    });
  }

  bool _clinicMatchesQuery(Map<String, dynamic> c, String q) {
    if (q.isEmpty) return true;
    final hay = [
      hospitalBranchDisplayTitle(c),
      hospitalAddressLine(c) ?? '',
      hospitalAreaLine(c) ?? '',
      c['organisation_name']?.toString() ?? '',
      if (c['organisation'] is Map)
        (c['organisation'] as Map)['name']?.toString() ?? '',
    ].join(' ').toLowerCase();
    return hay.contains(q);
  }

  List<Map<String, dynamic>> _filterClinics(
    List<Map<String, dynamic>> clinics,
  ) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return clinics;
    return [
      for (final c in clinics)
        if (_clinicMatchesQuery(c, q)) c,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final clinicsAsync = ref.watch(clinicsProvider);
    final city = ref.watch(selectedCityProvider);
    final clinics = clinicsAsync.valueOrNull ?? const <Map<String, dynamic>>[];
    void refresh() => ref.invalidate(clinicsProvider);

    var filtered = _filterClinics(clinics);
    // Local catalog search first; ask the server only when it finds nothing.
    final nearText = _query.trim();
    NearbyFallback? nearby;
    var nearbyPending = false;
    if (filtered.isEmpty && clinics.isNotEmpty && nearText.length >= 2) {
      if (_nearbyQuery != nearText) {
        nearbyPending = true;
      } else {
        final near = ref.watch(clinicSearchFallbackProvider(nearText));
        nearbyPending = near.isLoading;
        nearby = near.valueOrNull?.fallback;
        // Rows are already the closest to the searched area: no text filter.
        if (nearby != null) filtered = near.requireValue.rows;
      }
    }

    var kindPending = false;
    if (_kind != 'All') {
      final doctors = ref.watch(doctorsProvider);
      kindPending = doctors.isLoading && !doctors.hasValue;
      final departments = <String, Set<String>>{};
      for (final d in doctors.valueOrNull ?? const <Map<String, dynamic>>[]) {
        final name = '${d['department_name'] ?? ''}'.trim();
        if (name.isNotEmpty) departments.putIfAbsent('${d['clinic_id']}', () => {}).add(name);
      }
      filtered = [for (final c in filtered) if (hospitalFitsKind(_kind, departments['${c['id']}'] ?? const {})) c];
    }

    // One list, in the order of medislash.in/hospitals: networks are cards among the hospitals.
    final list = groupClinicsForDisplay(filtered, cityTitle: city.name, sortBy: nearby != null ? 'nearest' : 'relevance');
    final extrasAfter = list.length < 8 ? list.length : 8;
    final narrowed = nearText.isNotEmpty || _kind != 'All';

    final head = <Widget>[
      TabTitle(
        title: 'Hospitals',
        subtitle: clinicsAsync.hasValue ? '${groupClinicsForDisplay(clinics, cityTitle: city.name).length} in ${city.name}' : city.name,
        onSubtitleTap: () => showCityPickerSheet(context, ref, onChanged: refresh),
      ),
      SearchBox(
        controller: _search,
        hint: 'Hospital or area',
        onChanged: _onSearchChanged,
      ),
      const SizedBox(height: 10),
      ChipStrip(raised: true, labels: _kinds, selected: _kind, onTap: (k) => setState(() => _kind = k)),
      const SizedBox(height: 12),
      if (nearby != null) NearbyFallbackNotice(nearby.notice('hospitals'), padding: const EdgeInsets.only(bottom: 10)),
    ];

    final state = <Widget>[
      if (clinicsAsync.isLoading && clinics.isEmpty)
        const ListShimmerLoader(itemCount: 4, shrinkWrap: true)
      else if (clinicsAsync.hasError && clinics.isEmpty)
        ErrorStateView(message: '${clinicsAsync.error}', onRetry: refresh)
      else if (clinics.isEmpty)
        EmptyStateView(title: 'No hospitals in ${city.name}')
      else if (list.isEmpty && (nearbyPending || kindPending))
        const Padding(padding: EdgeInsets.all(AppSpacing.md), child: LinearProgressIndicator())
      else if (list.isEmpty)
        const EmptyStateView(title: 'No matches'),
    ];

    Widget card(int i) {
      final row = list[i];
      final away = nearby?.distanceLabelKm(row.distanceKm);
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: row.isNetwork
            ? HospitalPhotoCard(
                hospital: row.savingsItem,
                title: row.title,
                place: row.area,
                imageUrl: row.imageUrl,
                logo: organisationLogoUrl(row.hero).isNotEmpty,
                distance: away,
                onTap: () => context.push(_query.trim().length >= 2 ? '${row.route}?q=${Uri.encodeQueryComponent(_query.trim())}' : row.route),
              )
            : HospitalPhotoCard(hospital: row.hero, distance: away, onTap: () => _open(row.hero)),
      );
    }

    final extras = <Widget>[
      if (!narrowed && clinics.isNotEmpty) ...[
        AmbulanceCard(title: 'Need an ambulance?', subtitle: 'Request emergency support', onTap: () => context.push(RoutePaths.ambulance)),
        const SizedBox(height: 14),
      ],
    ];

    Widget pad(Widget sliver) => SliverPadding(padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen), sliver: sliver);

    return Scaffold(
      backgroundColor: AppColors.listBackground,
      body: DsWash(
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: () async => refresh(),
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    slivers: [
                      pad(SliverList.list(children: [...head, ...state])),
                      pad(SliverList.builder(itemCount: extrasAfter, itemBuilder: (_, i) => card(i))),
                      pad(SliverList.list(children: extras)),
                      pad(SliverList.builder(itemCount: list.length - extrasAfter, itemBuilder: (_, i) => card(i + extrasAfter))),
                      const SliverToBoxAdapter(child: SizedBox(height: 12)),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  void _open(Map<String, dynamic> h) => openHospital(context, h, q: _query);
}

/// [q] is the search that led here; the hospital page shows what matches it first.
void openHospital(BuildContext context, Map<String, dynamic> h, {String q = ''}) =>
    context.push('/hospital/${Uri.encodeComponent(hospitalBranchDisplayTitle(h))}/${clinicRouteSegment(h)}${q.trim().isEmpty ? '' : '?q=${Uri.encodeQueryComponent(q.trim())}'}');

/// List card: photo, OPD saving, name, area and the other savings.
final class HospitalPhotoCard extends StatelessWidget {
  const HospitalPhotoCard({super.key, required this.hospital, required this.onTap, this.distance, this.title, this.place, this.imageUrl, this.logo = false});

  /// Overrides used for a hospital network.
  final String? title;
  final String? place;
  final String? imageUrl;

  /// The image is a logo: shown whole on white.
  final bool logo;

  final Map<String, dynamic> hospital;
  final String? distance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final savings = hospitalSavings(hospital);
    final where = place ?? hospitalPlace(hospital);
    return DsCard(
      onTap: onTap,
      radius: 24,
      padding: const EdgeInsets.all(8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AspectRatio(
          aspectRatio: 332 / 170,
          child: Stack(fit: StackFit.expand, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(17),
              child: Container(
                // Photos and logos both fill the card edge to edge, like the in-house cards.
                color: logo ? AppColors.primaryTint : null,
                child: NetworkMediaImage(url: imageUrl ?? entityImageUrl(hospital), fit: BoxFit.cover, placeholderIcon: Icons.apartment_outlined, backgroundColor: logo ? Colors.white : AppColors.primaryTint, memCacheWidth: 900),
              ),
            ),
            if (hospitalNabh(hospital)) const Positioned(left: 10, top: 10, child: PhotoPill(text: 'NABH accredited', dark: true)),
            if (savings.opd > 0) Positioned(left: 10, bottom: 10, child: PhotoPill(figure: '${formatPercent(savings.opd)}%', text: 'off OPD')),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(9, 11, 9, 7),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title ?? hospitalCardTitle(hospital), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textPrimary, fontSize: 16.5, height: 1.25, fontWeight: FontWeight.w700, letterSpacing: -0.4)),
            if (where.isNotEmpty) PlaceLine([where, if (distance != null && distance!.isNotEmpty) distance!].join(' · ')),
            const SizedBox(height: 11),
            Row(children: [
              Expanded(
                child: Wrap(spacing: 6, runSpacing: 6, children: [
                  if (savings.labs > 0) SavingPill(percent: savings.labs, text: 'off lab tests', background: AppColors.secondaryTint),
                  if (savings.admission > 0) SavingPill(percent: savings.admission, text: 'off admission', background: AppColors.secondaryTint),
                ]),
              ),
              const SizedBox(width: 8),
              ExcludeSemantics(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                  decoration: BoxDecoration(color: AppColors.action, borderRadius: BorderRadius.circular(13)),
                  child: const Text('View', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
                ),
              ),
            ]),
          ]),
        ),
      ]),
    );
  }
}


/// Emergency card with the ambulance art.
final class AmbulanceCard extends StatelessWidget {
  const AmbulanceCard({super.key, required this.title, required this.subtitle, required this.onTap});

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => DsCard(
        radius: 20,
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(color: AppColors.error, fontSize: 14.5, fontWeight: FontWeight.w700)),
              Text(subtitle, style: TextStyle(color: AppColors.error, fontSize: 12)),
            ]),
          ),
          Image.asset('assets/design/amb.webp', width: 84, height: 56, fit: BoxFit.contain, excludeFromSemantics: true),
        ]),
      );
}

final hospitalOrgLocationsProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String>((
      ref,
      slug,
    ) async {
      final city = ref.watch(selectedCityProvider);
      final orgRes = await ref
          .read(apiClientProvider)
          .get(
            'public/clinic-organisations/$slug',
            query: {'city_id': '${city.id}'},
          );
      final orgData = orgRes.mapData ?? {};
      final orgId =
          orgData['id']?.toString() ?? orgData['organisation_id']?.toString();
      final clinicsRes = await ref
          .read(apiClientProvider)
          .get(
            ApiEndpoints.getClinics,
            query: {
              'city_id': '${city.id}',
              if (orgId != null && orgId.isNotEmpty) 'organisation_id': orgId,
              'organisation_slug': slug,
            },
          );
      final clinics = clinicsRes.listData;
      if (clinics.isNotEmpty) return clinics;
      final data = orgRes.data;
      if (data is List) {
        return [
          for (final item in data)
            if (item is Map<String, dynamic>)
              item
            else if (item is Map)
              Map<String, dynamic>.from(item),
        ];
      }
      if (data is Map && data['locations'] is List) {
        return [
          for (final item in data['locations'] as List)
            if (item is Map<String, dynamic>)
              item
            else if (item is Map)
              Map<String, dynamic>.from(item),
        ];
      }
      return orgRes.listData;
    });

/// Every branch of an organisation, whichever the city.
final hospitalOrgAllProvider = FutureProvider.family<List<Map<String, dynamic>>, String>((ref, slug) async {
  final res = await ref.read(apiClientProvider).get(ApiEndpoints.getClinics, query: {'active': '1', 'organisation_slug': slug});
  return [for (final c in res.listData) if ('${c['organisation_slug']}' == slug) c];
});

/// Branch grid of one hospital organisation.
final class HospitalOrgScreen extends ConsumerStatefulWidget {
  const HospitalOrgScreen({super.key, required this.slug, this.query = ''});
  final String slug;

  /// The search that led here, passed on to the branch that is opened.
  final String query;

  @override
  ConsumerState<HospitalOrgScreen> createState() => _HospitalOrgScreenState();
}

final class _HospitalOrgScreenState extends ConsumerState<HospitalOrgScreen> {
  final _search = TextEditingController();
  String _query = '';
  var _searching = false;

  /// City id picked with the chips; empty for every city, null until chosen.
  String? _cityFilter;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matchesQuery(Map<String, dynamic> item, String q) {
    if (q.isEmpty) return true;
    final hay = [
      hospitalBranchDisplayTitle(item),
      hospitalAddressLine(item) ?? '',
      hospitalAreaLine(item) ?? '',
    ].join(' ').toLowerCase();
    return hay.contains(q);
  }

  void _handleBack() => context.canPop() ? context.pop() : context.go(RoutePaths.hospitals);

  @override
  Widget build(BuildContext context) {
    final org = ref.watch(hospitalOrgLocationsProvider(widget.slug));
    final city = ref.watch(selectedCityProvider);
    final everywhere = ref.watch(hospitalOrgAllProvider(widget.slug)).valueOrNull ?? const <Map<String, dynamic>>[];
    void refresh() {
      ref.invalidate(hospitalOrgLocationsProvider(widget.slug));
      ref.invalidate(hospitalOrgAllProvider(widget.slug));
    }

    final items = org.valueOrNull ?? const <Map<String, dynamic>>[];
    // Every branch of the network, the selected city's first.
    final seen = <String>{};
    final all = [for (final c in [...items, ...everywhere]) if (seen.add('${c['id']}')) c];
    final name = all.isEmpty ? 'Hospital locations' : _orgDisplayName(all);
    final cities = <String, (String, int)>{};
    for (final c in all) {
      final id = '${c['city_id']}';
      final title = '${c['city_title'] ?? ''}'.trim();
      final label = title.isNotEmpty ? title : (id == '${city.id}' ? city.name : 'Other');
      cities[id] = (label, (cities[id]?.$2 ?? 0) + 1);
    }
    final picked = cities.containsKey(_cityFilter) || _cityFilter == '' ? _cityFilter! : (cities.containsKey('${city.id}') ? '${city.id}' : '');
    final q = _query.trim().toLowerCase();
    final pos = ref.watch(userPositionProvider).valueOrNull;
    // Nearest branch first once the phone's position is known.
    final shown = nearestFirst([for (final c in all) if ((picked.isEmpty || '${c['city_id']}' == picked) && _matchesQuery(c, q)) c], pos);
    // The figures follow the city chip, so they match the branches listed.
    final savings = [for (final c in all) if (picked.isEmpty || '${c['city_id']}' == picked) hospitalSavings(c)];
    final figures = <List<double>>[
      [for (final v in savings) v.opd],
      [for (final v in savings) v.labs],
      [for (final v in savings) v.admission],
    ];
    final tiers = <(double, String)>[
      for (final (i, label) in const ['OPD', 'lab tests', 'admission'].indexed)
        if (figures[i].any((v) => v > 0)) (figures[i].reduce((a, b) => a > b ? a : b), label),
    ];
    final differs = figures.any((f) => f.where((v) => v > 0).toSet().length > 1);
    final chips = {'': 'All ${all.length}', for (final e in cities.entries) e.key: '${e.value.$1} ${e.value.$2}'};
    final config = ref.watch(appConfigProvider).valueOrNull;
    final support = configValue(config, 'medislash_phone', configValue(config, 'phone'));
    Widget pad(Widget sliver) => SliverPadding(padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen), sliver: sliver);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: OverlapProfile(
          title: name,
          header: PhotoHero(
            imageUrl: all.map(entityImageUrl).firstWhere((u) => u.isNotEmpty, orElse: () => ''),
            title: name,
            place: all.isEmpty ? '' : '${all.length} branch${all.length == 1 ? '' : 'es'}${cities.length > 1 ? ' in ${cities.length} cities' : ''}',
          ),
          headerHeight: photoHeroHeight(context),
          onBack: _handleBack,
          actions: [
            if (all.length > 8)
              OverlapButton(
                tooltip: 'Search branches',
                icon: _searching ? Icons.close_rounded : Icons.search_rounded,
                onPressed: () => setState(() {
                  _searching = !_searching;
                  if (!_searching) {
                    _search.clear();
                    _query = '';
                  }
                }),
              ),
          ],
          onRefresh: () async => refresh(),
          slivers: [
            pad(SliverList.list(children: [
              if (_searching) ...[SearchBox(controller: _search, hint: 'Search branch, area, address', onChanged: (v) => setState(() => _query = v)), const SizedBox(height: 12)],
              if (org.isLoading && all.isEmpty) const Padding(padding: EdgeInsets.only(top: 12), child: ListShimmerLoader(itemCount: 4, shrinkWrap: true)),
              if (org.hasError && all.isEmpty) ErrorStateView(message: '${org.error}', onRetry: refresh),
              if (org.hasValue && all.isEmpty) const EmptyStateView(title: 'No locations listed yet'),
              if (tiers.isNotEmpty) SavingsHighlight(tiers: tiers, heading: picked.isNotEmpty && cities.length > 1 ? 'Savings in ${cities[picked]!.$1}' : all.length > 1 ? 'Savings across the network' : 'Your MediSlash savings', upTo: differs),
              if (all.isNotEmpty) const PartTitle('Branches', top: 20),
              if (cities.length > 1)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: ChipStrip(
                    labels: chips.values.toList(),
                    selected: chips[picked]!,
                    onTap: (label) => setState(() => _cityFilter = chips.entries.firstWhere((e) => e.value == label).key),
                  ),
                ),
              if (all.isNotEmpty && shown.isEmpty) const EmptyStateView(title: 'No matching branches'),
            ])),
            pad(SliverList.builder(
              itemCount: shown.length,
              itemBuilder: (context, i) => Padding(padding: const EdgeInsets.only(bottom: 14), child: _BranchCard(branch: shown[i], away: pos == null ? null : awayLabel(kmFrom(pos, shown[i])), query: widget.query)),
            )),
            pad(SliverList.list(children: [
              const DsLabel('Need help?'),
              DsGroup(children: [
                if (support.isNotEmpty) DsRow(icon: AppIcons.phone, title: 'Call MediSlash', subtitle: support, onTap: () => launchUrl(Uri(scheme: 'tel', path: support.replaceAll(RegExp(r'[^0-9+]'), '')))),
                DsRow(icon: AppIcons.help, tone: DsTone.green, title: 'Questions and answers', subtitle: 'How visits and payments work', onTap: () => context.push(RoutePaths.faq)),
              ]),
              const SizedBox(height: 28),
            ])),
          ],
        ),
      ),
    );
  }
}

/// One branch: a large photo with its name, then the address and directions.
final class _BranchCard extends StatelessWidget {
  const _BranchCard({required this.branch, this.away, this.query = ''});

  final Map<String, dynamic> branch;
  final String? away;
  final String query;

  @override
  Widget build(BuildContext context) {
    final opd = hospitalSavings(branch).opd;
    final city = '${branch['city_title'] ?? ''}'.trim();
    final title = branchShortName(branch);
    final address = (hospitalAddressLine(branch) ?? '').replaceAll(RegExp(r'\s*\n\s*'), ' ').replaceAll(RegExp(r'[,\s]+$'), '');
    final lat = '${branch['latitude'] ?? ''}'.trim(), lng = '${branch['longitude'] ?? ''}'.trim();
    final where = lat.isNotEmpty && lng.isNotEmpty ? '$lat,$lng' : '${hospitalCardTitle(branch)} $address';
    return DsCard(
      radius: 26,
      padding: const EdgeInsets.all(7),
      onTap: () => openHospital(context, branch, q: query),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: AspectRatio(
            aspectRatio: 16 / 9.4,
            child: Stack(fit: StackFit.expand, children: [
              NetworkMediaImage(url: entityImageUrl(branch), fit: BoxFit.cover, placeholderIcon: Icons.apartment_outlined, backgroundColor: AppColors.primaryTint, memCacheWidth: 900),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00101828), Color(0x33101828), Color(0xE6101828)], stops: [0.35, 0.58, 1]),
                ),
              ),
              if (opd > 0) Positioned(left: 11, top: 11, child: PhotoPill(figure: '${formatPercent(opd)}%', text: 'off OPD')),
              Positioned(
                left: 15,
                right: 15,
                bottom: 13,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 20, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
                  if ((city.isNotEmpty && city != title) || away != null) Text([if (away != null) away!, if (city.isNotEmpty && city != title) city].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xE6FFFFFF), fontSize: 12.5)),
                ]),
              ),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(9, 9, 3, 4),
          child: Row(children: [
            Expanded(child: Text(address.isEmpty ? 'View hospital' : address, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textMuted, fontSize: 12, height: 1.4))),
            const SizedBox(width: 10),
            IconButton(
              tooltip: 'Directions to $title',
              onPressed: () => launchUrl(Uri.https('www.google.com', '/maps/dir/', {'api': '1', 'destination': where}), mode: LaunchMode.externalApplication),
              style: IconButton.styleFrom(backgroundColor: AppColors.primaryTint, foregroundColor: AppColors.primary, minimumSize: const Size(44, 44)),
              icon: const Icon(Icons.directions_outlined, size: 21),
            ),
          ]),
        ),
      ]),
    );
  }
}

String _orgDisplayName(List<Map<String, dynamic>> items) {
  if (items.isEmpty) return 'Hospital locations';
  final first = items.first;
  final fromOrg = first['organisation'] is Map
      ? (first['organisation'] as Map)['name']?.toString()
      : first['organisation_name']?.toString();
  final name = fromOrg?.trim();
  if (name != null && name.isNotEmpty) return name;
  return 'Hospital locations';
}
