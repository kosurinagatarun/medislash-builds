import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/api/catalog_cache.dart';
import 'package:medislashapk/core/location/selected_city_provider.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/account/presentation/account_screens.dart' show cityLandingProvider;
import 'package:medislashapk/features/book/presentation/department_catalog_screens.dart' show departmentShortName;
import 'package:medislashapk/features/home/presentation/widgets/home_design.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/shared/widgets/design/wash_page.dart';
import 'package:medislashapk/shared/widgets/network_media_image.dart';

/// What the picker hands back: a new city, a screen to open, or both.
typedef CityPick = ({SelectedCity? city, String? open});

final citiesProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final res = await ref.read(apiClientProvider).get(ApiEndpoints.getCities);
  // Import leftovers named like "ImpCy 25250081" are not places.
  return [
    for (final c in res.listData)
      if (!RegExp(r'^ImpCy \d+$').hasMatch('${c['title'] ?? c['name']}')) c,
  ];
});

/// Cities listed before "See all".
const _featuredCities = ['Hyderabad', 'Vijayawada', 'Visakhapatnam', 'Chennai', 'Pune'];

/// Search shortcuts for neighbourhoods.
const kHyderabadAreas = [
  'Kukatpally',
  'Madhapur',
  'Gachibowli',
  'Banjara Hills',
  'Kondapur',
  'Miyapur',
  'Dilsukhnagar',
  'Secunderabad',
  'LB Nagar',
  'Ameerpet',
];

String _cityName(Map<String, dynamic> c) => (c['title'] ?? c['name'] ?? 'City').toString();

int _cityId(Map<String, dynamic> c) => int.tryParse('${c['id']}') ?? 1;

SelectedCity _toCity(Map<String, dynamic> c) => SelectedCity(id: _cityId(c), name: _cityName(c));

final class CityPickerScreen extends ConsumerStatefulWidget {
  const CityPickerScreen({super.key});

  @override
  ConsumerState<CityPickerScreen> createState() => _CityPickerScreenState();
}

final class _CityPickerScreenState extends ConsumerState<CityPickerScreen> {
  String _query = '';
  bool _all = false;
  bool _locating = false;

  void _close([CityPick? pick]) => Navigator.of(context).pop(pick);

  Future<void> _locate(List<Map<String, dynamic>> cities) async {
    setState(() => _locating = true);
    try {
      final res = await ref.read(apiClientProvider).get(ApiEndpoints.getCurrentCity);
      final id = int.tryParse('${res.mapData?['city_id']}');
      final match = cities.where((c) => _cityId(c) == id);
      if (match.isEmpty) throw ApiException('Could not find your city. Please pick it from the list.');
      if (!mounted) return;
      final slug = match.first['slug']?.toString() ?? '';
      _close((city: _toCity(match.first), open: slug.isEmpty ? null : '/locations/$slug'));
    } catch (e) {
      if (!mounted) return;
      setState(() => _locating = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cities = ref.watch(citiesProvider);
    final selected = ref.watch(selectedCityProvider);
    return WashPage(
      title: 'Choose city',
      onBack: _close,
      body: cities.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(message: e.toString(), onRetry: () => ref.invalidate(citiesProvider)),
        data: (rows) {
          final q = _query.trim().toLowerCase();
          int rank(Map<String, dynamic> c) {
            if (_cityId(c) == selected.id) return -1;
            final i = _featuredCities.indexOf(_cityName(c));
            return i < 0 ? _featuredCities.length : i;
          }

          final ordered = [...rows]..sort((a, b) {
              final r = rank(a).compareTo(rank(b));
              return r != 0 ? r : _cityName(a).compareTo(_cityName(b));
            });
          final matches = q.isEmpty
              ? ordered
              : [for (final c in ordered) if ('${_cityName(c)} ${c['state_title'] ?? ''}'.toLowerCase().contains(q)) c];
          final short = ordered.where((c) => rank(c) < _featuredCities.length).length;
          final visible = q.isEmpty && !_all ? matches.take(short.clamp(1, 6)).toList() : matches;
          return ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 13, AppSpacing.screen, 28),
            children: [
              TextField(
                onChanged: (v) => setState(() => _query = v),
                textInputAction: TextInputAction.search,
                style: TextStyle(color: AppColors.textPrimary, fontSize: 14.5, fontWeight: FontWeight.w600),
                decoration: dsInput(hint: 'Search city', icon: Icons.search_rounded).copyWith(
                  fillColor: AppColors.surfaceSubtle,
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(17), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 13),
              Material(
                color: AppColors.primaryTint,
                borderRadius: BorderRadius.circular(20),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: _locating ? null : () => _locate(rows),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(children: [
                      Container(
                        width: 47,
                        height: 47,
                        decoration: BoxDecoration(color: AppColors.surfaceSubtle, borderRadius: BorderRadius.circular(15)),
                        child: _locating
                            ? const Padding(padding: EdgeInsets.all(13), child: CircularProgressIndicator(strokeWidth: 2))
                            : Icon(Icons.location_on_outlined, color: AppColors.textPrimary, size: 21),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Use my location', style: TextStyle(color: AppColors.textPrimary, fontSize: 15.5, fontWeight: FontWeight.w700, letterSpacing: -0.25)),
                          Text('Find doctors near you', style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: 2),
              for (final (i, c) in visible.indexed)
                _CityRow(
                  name: _cityName(c),
                  state: c['state_title']?.toString() ?? '',
                  selected: _cityId(c) == selected.id,
                  green: i.isOdd,
                  divider: i < visible.length - 1,
                  onTap: () => _close((city: _toCity(c), open: null)),
                ),
              if (matches.isEmpty)
                Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Text('No city matched', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textMuted))),
              if (visible.length < matches.length)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(onPressed: () => setState(() => _all = true), child: Text('See all ${matches.length} cities', style: const TextStyle(fontWeight: FontWeight.w700))),
                ),
              if (q.isEmpty && selected.name == 'Hyderabad') ...[
                const DsLabel('Popular areas in Hyderabad', top: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 10,
                  children: [
                    for (final area in kHyderabadAreas)
                      DsChoice(label: area, selected: false, onTap: () => _close((city: null, open: '${RoutePaths.search}?q=${Uri.encodeQueryComponent(area)}'))),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

final class _CityRow extends StatelessWidget {
  const _CityRow({required this.name, required this.state, required this.selected, required this.green, required this.divider, required this.onTap});

  final String name;
  final String state;
  final bool selected;
  final bool green;
  final bool divider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 13),
            decoration: BoxDecoration(border: divider ? Border(bottom: BorderSide(color: AppColors.border)) : null),
            child: Row(children: [
              Container(
                width: 47,
                height: 47,
                decoration: BoxDecoration(color: AppColors.surfaceSubtle, borderRadius: BorderRadius.circular(15)),
                child: Icon(Icons.local_hospital_outlined, size: 22, color: green ? AppColors.success : AppColors.primary),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textPrimary, fontSize: 15.5, fontWeight: FontWeight.w700, letterSpacing: -0.25)),
                  if (state.isNotEmpty) Text(state, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
                ]),
              ),
              if (selected)
                Icon(Icons.check_rounded, color: AppColors.success, size: 23)
              else
                Container(width: 22, height: 22, margin: const EdgeInsets.only(right: 1), decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.disabled.withValues(alpha: 0.7), width: 2))),
            ]),
          ),
        ),
      );
}

// ---------------------------------------------------------------- city page

final partnerLogosProvider = FutureProvider<List<Map<String, dynamic>>>((ref) => cachedList(ref, ApiEndpoints.publicPartnerLogos));

typedef _CityQuery = ({String endpoint, int cityId, bool homepage});

final _cityListProvider = FutureProvider.family<List<Map<String, dynamic>>, _CityQuery>((ref, q) {
  return cachedList(ref, q.endpoint, query: {
    'city_id': '${q.cityId}',
    if (q.endpoint == ApiEndpoints.diagnosticCentres) 'status': 'approved' else if (q.endpoint != ApiEndpoints.getDepartmentsActive) 'active': '1',
    if (q.homepage) 'for_homepage': '1',
  });
});

String _grouped(int n) => n.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');

/// Landing page of one city (website `/locations/:slug`).
final class CityPageScreen extends ConsumerWidget {
  const CityPageScreen({super.key, required this.citySlug});

  final String citySlug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final landing = ref.watch(cityLandingProvider(citySlug));
    void back() => dsGoBack(context);
    return landing.when(
      loading: () => WashPage(title: 'City', onBack: back, body: const LoadingView()),
      error: (e, _) => WashPage(title: 'City', onBack: back, body: ErrorStateView(message: e.toString(), onRetry: () => ref.invalidate(cityLandingProvider(citySlug)))),
      data: (data) {
        final name = (data['title'] ?? data['name'] ?? data['city'] ?? citySlug).toString();
        final id = int.tryParse('${data['id'] ?? data['city_id']}');
        List<Map<String, dynamic>>? load(String endpoint, {bool homepage = false}) =>
            id == null ? null : ref.watch(_cityListProvider((endpoint: endpoint, cityId: id, homepage: homepage))).valueOrNull;
        final departments = load(ApiEndpoints.getDepartmentsActive) ?? const [];
        final doctors = load(ApiEndpoints.getDoctors);
        final hospitals = load(ApiEndpoints.getClinics);
        final labs = load(ApiEndpoints.diagnosticCentres);
        final featured = load(ApiEndpoints.getClinics, homepage: true) ?? const [];
        final partners = ref.watch(partnerLogosProvider).valueOrNull ?? const [];

        // Catalogue screens follow the selected city, so choose this one first.
        Future<void> open(String path, {bool tab = false}) async {
          if (id != null) await ref.read(selectedCityProvider.notifier).setCity(SelectedCity(id: id, name: name));
          if (!context.mounted) return;
          tab ? context.go(path) : context.push(path);
        }

        return WashPage(
          title: name,
          onBack: back,
          body: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 16, AppSpacing.screen, 0),
                child: DsGradientPanel(
                  radius: 26,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Care in', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
                      Text(name, style: const TextStyle(color: Colors.white, fontSize: 32, height: 1.15, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
                      const SizedBox(height: 10),
                      FilledButton(
                        onPressed: () => open(RoutePaths.doctors, tab: true),
                        style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF14598F), minimumSize: const Size(48, 37), padding: const EdgeInsets.symmetric(horizontal: 16), shape: const StadiumBorder()),
                        child: const Row(mainAxisSize: MainAxisSize.min, children: [
                          Text('Find doctors', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                          SizedBox(width: 8),
                          Icon(Icons.arrow_forward_rounded, size: 15),
                        ]),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 15, AppSpacing.screen, 0),
                child: DsCard(
                  radius: 20,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  child: IntrinsicHeight(
                    child: Row(children: [
                      _Count(doctors?.length, 'doctors', () => open(RoutePaths.doctors, tab: true)),
                      VerticalDivider(width: 1, color: AppColors.border),
                      _Count(hospitals?.length, 'hospitals', () => open(RoutePaths.hospitals, tab: true)),
                      VerticalDivider(width: 1, color: AppColors.border),
                      _Count(labs?.length, 'lab centres', () => open(RoutePaths.diagnostics, tab: true)),
                    ]),
                  ),
                ),
              ),
              if (departments.isNotEmpty) ...[
                DsSectionHeader('Departments', actionLabel: 'See all', onAction: () => open(RoutePaths.departments)),
                SizedBox(
                  height: 76 + 18 * MediaQuery.textScalerOf(context).scale(1),
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                    itemCount: departments.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (_, i) => _Department(departments[i], () => open('/department/${departmentRouteSegment(departments[i])}')),
                  ),
                ),
              ],
              TopHospitals(
                title: 'Hospitals',
                items: featured.isNotEmpty ? featured : (hospitals ?? const []),
                onViewAll: () => open(RoutePaths.hospitals, tab: true),
                partners: partners,
              ),
              if (id != null && (hospitals == null)) const Padding(padding: EdgeInsets.all(AppSpacing.screen), child: LinearProgressIndicator(minHeight: 2)),
            ],
          ),
        );
      },
    );
  }
}

final class _Count extends StatelessWidget {
  const _Count(this.count, this.label, this.onTap);

  final int? count;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: InkWell(
          onTap: onTap,
          child: Column(children: [
            FittedBox(fit: BoxFit.scaleDown, child: Text(count == null ? '–' : _grouped(count!), style: TextStyle(color: AppColors.textPrimary, fontSize: 21, height: 1.4, fontWeight: FontWeight.w800, letterSpacing: -0.6))),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textMuted, fontSize: 11.5, fontWeight: FontWeight.w600)),
          ]),
        ),
      );
}

final class _Department extends StatelessWidget {
  const _Department(this.row, this.onTap);

  final Map<String, dynamic> row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final title = (row['title'] ?? row['name'] ?? '').toString();
    return Semantics(
      button: true,
      label: title,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: SizedBox(
          width: 70,
          child: Column(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: NetworkMediaImage(url: entityImageUrl(row), width: 70, height: 70, fit: BoxFit.cover, backgroundColor: AppColors.surfaceSubtle, memCacheWidth: 230),
            ),
            const SizedBox(height: 5),
            // A long name may run a little into the gap on either side.
            SizedBox(
              height: 16 * MediaQuery.textScalerOf(context).scale(1),
              child: OverflowBox(
                maxWidth: 80,
                child: Text(departmentShortName(title), maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textPrimary, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: -0.1)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
