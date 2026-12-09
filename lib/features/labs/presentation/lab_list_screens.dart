import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:medislashapk/core/location/selected_city_provider.dart';
import 'package:medislashapk/core/location/user_position.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_icons.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/labs/data/lab_catalog_logic.dart';
import 'package:medislashapk/features/labs/presentation/lab_search_screen.dart' show LiveLabResults;
import 'package:medislashapk/features/labs/presentation/lab_tests_screens.dart';
import 'package:medislashapk/features/labs/presentation/lab_widgets.dart';
import 'package:medislashapk/features/labs/presentation/labs_screens.dart';
import 'package:medislashapk/features/map/presentation/map_screen.dart' show mapShowLabsProvider;
import 'package:medislashapk/shared/utils/city_picker.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/shared/widgets/design/overlap_profile.dart';

/// Area, order and home-collection filters shared by the lab lists.
final class LabFilters {
  const LabFilters({this.localityId, this.sortKey = '', this.homeOnly = false});

  final String? localityId;

  /// Empty means the default order.
  final String sortKey;
  final bool homeOnly;

  bool get active => localityId != null || sortKey.isNotEmpty || homeOnly;
}

Future<LabFilters?> showLabFilterSheet(BuildContext context, WidgetRef ref, LabFilters current, {VoidCallback? onCity}) {
  var localityId = current.localityId;
  var sortKey = current.sortKey;
  var homeOnly = current.homeOnly;
  return showModalBottomSheet<LabFilters>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final localities = ref.read(localitiesProvider).valueOrNull ?? const <Map<String, dynamic>>[];
        return Padding(
          padding: EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, 16 + MediaQuery.viewPaddingOf(ctx).bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Filter labs', style: TextStyle(color: AppColors.textPrimary, fontSize: 18, fontWeight: FontWeight.w700)),
            if (onCity != null) ...[
              const DsLabel('City'),
              DsGroup(children: [
                DsRow(
                  icon: AppIcons.location,
                  title: ref.read(selectedCityProvider).name,
                  subtitle: 'Change city',
                  onTap: () {
                    Navigator.pop(ctx);
                    showCityPickerSheet(context, ref, onChanged: onCity);
                  },
                ),
              ]),
            ],
            if (localities.isNotEmpty) ...[
              const DsLabel('Area'),
              DropdownButtonFormField<String?>(
                initialValue: localities.any((l) => '${l['id']}' == localityId) ? localityId : null,
                isExpanded: true,
                decoration: dsInput(),
                items: [
                  const DropdownMenuItem(value: null, child: Text('All areas')),
                  for (final l in localities) DropdownMenuItem(value: '${l['id']}', child: Text('${l['name'] ?? 'Area'}', overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => set(() => localityId = v),
              ),
            ],
            const DsLabel('Sort'),
            DsSegmented<String>(
              segments: const {'': 'Name A-Z', 'name-desc': 'Name Z-A'},
              value: sortKey,
              onChanged: (v) => set(() => sortKey = v),
            ),
            const SizedBox(height: 8),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Home collection only', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              value: homeOnly,
              onChanged: (v) => set(() => homeOnly = v),
            ),
            const SizedBox(height: 8),
            DsButton('Show labs', arrow: false, onPressed: () => Navigator.pop(ctx, LabFilters(localityId: localityId, sortKey: sortKey, homeOnly: homeOnly))),
            TextButton(onPressed: () => Navigator.pop(ctx, const LabFilters()), child: const Text('Clear filters')),
          ]),
        );
      },
    ),
  );
}

List<Map<String, dynamic>> _filterCentres(List<Map<String, dynamic>> centres, String query, LabFilters f, String city, {bool packagesOnly = false}) {
  final rows = [
    for (final c in centres)
      if (!packagesOnly || labPercent(c) > 0) LabListingRow(isNetwork: false, title: labCentreName(c), centres: [c], hero: c),
  ];
  final matched = filterLabRowsTolerant(
    rows: rows,
    query: query,
    homeCollectionOnly: f.homeOnly,
    sortKey: f.sortKey.isEmpty ? 'name-asc' : f.sortKey,
    localityId: f.localityId,
    cityName: city,
  );
  final found = {for (final r in matched.rows) r.primary};
  // Brand names are not part of the row text, so match them here as well.
  final q = query.trim().toLowerCase();
  if (q.isNotEmpty) {
    for (final r in rows) {
      final c = r.primary;
      if (found.contains(c)) continue;
      if (f.homeOnly && !labHomeCollection(c)) continue;
      if (f.localityId != null && '${c['locality_id']}' != f.localityId) continue;
      if ('${labTitle(c)} ${labArea(c)}'.toLowerCase().contains(q)) found.add(c);
    }
  }
  if (f.sortKey.isEmpty) return interleaveLabs([for (final c in centres) if (found.contains(c)) c]);
  final list = found.toList()..sort((a, b) => '${labTitle(a)} ${labArea(a)}'.toLowerCase().compareTo('${labTitle(b)} ${labArea(b)}'.toLowerCase()));
  return f.sortKey == 'name-desc' ? list.reversed.toList() : list;
}

/// Brands of the current city, biggest discount first.
List<({String name, String slug, int count, double percent, Map<String, dynamic> hero})> labBrands(List<Map<String, dynamic>> centres) {
  final rows = [
    for (final r in groupLabCentres(centres))
      (
        name: r.title,
        slug: r.isNetwork ? labOrgSlug(r.primary) : '',
        count: r.branchCount,
        percent: r.centres.fold<double>(0, (m, c) => labPercent(c) > m ? labPercent(c) : m),
        hero: r.primary,
      ),
  ];
  rows.sort((a, b) => b.percent != a.percent ? b.percent.compareTo(a.percent) : b.count.compareTo(a.count));
  return rows;
}

void openLabBrand(BuildContext context, ({String name, String slug, int count, double percent, Map<String, dynamic> hero}) b) =>
    b.slug.isEmpty ? openLabCentre(context, b.hero) : context.push('/diagnostics/org/${b.slug}');

/// Labs tab.
final class DiagnosticCentresScreen extends ConsumerStatefulWidget {
  const DiagnosticCentresScreen({super.key});

  @override
  ConsumerState<DiagnosticCentresScreen> createState() => _DiagnosticCentresScreenState();
}

final class _DiagnosticCentresScreenState extends ConsumerState<DiagnosticCentresScreen> {
  final _search = TextEditingController();
  var _filters = const LabFilters();
  var _packages = false;

  /// What the labs-offering results use: the typed word, a moment after the last key.
  var _live = '';
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _typed(String v) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () {
      if (mounted) setState(() => _live = v.trim());
    });
  }

  void _refresh() {
    ref.invalidate(diagnosticCentresProvider);
    ref.invalidate(localitiesProvider);
  }

  @override
  Widget build(BuildContext context) {
    final centresAsync = ref.watch(diagnosticCentresProvider);
    ref.watch(localitiesProvider);
    final city = ref.watch(selectedCityProvider);
    final centres = centresAsync.valueOrNull ?? const <Map<String, dynamic>>[];
    final query = _search.text.trim();
    final narrowed = query.isNotEmpty || _filters.active || _packages;
    // One list, in the order of medislash.in/diagnostics: organisations are rows among the labs.
    final rows = websiteLabRows(
      _filterCentres(centres, query, _filters, city.name, packagesOnly: _packages),
      descending: _filters.sortKey == 'name-desc',
      cityTitle: city.name,
    );
    final best = labBrands(centres).where((b) => b.percent > 0).firstOrNull;
    final cartCount = ref.watch(labCartCountProvider);

    final head = <Widget>[
      TabTitle(
        title: 'Lab tests',
        subtitle: 'Home collection or visit the lab',
        trailing: cartCount > 0
            ? IconButton(
                tooltip: 'Cart',
                onPressed: () => context.push(RoutePaths.diagnosticsCart),
                icon: Badge(label: Text('$cartCount'), child: Icon(Icons.shopping_cart_outlined, color: AppColors.primary)),
              )
            : null,
      ),
      if (best != null) ...[
        DsPromo(
          title: 'Packages up to ${formatPercent(best.percent)}% off',
          subtitle: 'At ${best.name}',
          art: 'art_blood',
          actionLabel: 'View tests',
          onAction: () => openLabCentre(context, best.hero),
        ),
        const SizedBox(height: 10),
      ],
      SearchBox(
        controller: _search,
        hint: 'Test or lab name',
        onChanged: _typed,
        // The keyboard's Search key shows the labs for this word at once.
        onSubmitted: (v) {
          _debounce?.cancel();
          setState(() => _live = v.trim());
          FocusScope.of(context).unfocus();
        },
        buttonIcon: Icons.tune_rounded,
        buttonLabel: 'Filter labs',
        badge: _filters.active,
        onButton: () async {
          final next = await showLabFilterSheet(context, ref, _filters, onCity: _refresh);
          if (next != null && mounted) setState(() => _filters = next);
        },
      ),
      const SizedBox(height: 10),
      ChipStrip(
        raised: true,
        labels: const ['All', 'Blood', 'Diabetes', 'Packages'],
        selected: _packages ? 'Packages' : 'All',
        onTap: (l) {
          if (l == 'Blood' || l == 'Diabetes') {
            context.push('${RoutePaths.labSearch}?q=${l.toLowerCase()}');
          } else {
            setState(() => _packages = l == 'Packages');
          }
        },
      ),
      const SizedBox(height: 10),
      // Right under the box, not after the lab list, so a test search is always one tap away.
      // Labs that offer what is being typed, live: price, distance and Add, like a food-delivery search.
      if (_live.length >= 2) ...[
        LiveLabResults(query: _live),
        const SizedBox(height: 10),
      ],
    ];

    final tail = <Widget>[
      if (!narrowed && centres.isNotEmpty) CommonTests(title: 'Common tests', onSeeAll: () => context.push(RoutePaths.labTests)),
      const SizedBox(height: 14),
      Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(width: 100, child: ArtTile(asset: 'assets/design/art_blood.webp', label: 'My lab orders', onTap: () => context.push(RoutePaths.diagnosticOrders))),
      ),
    ];

    final body = <Widget>[
      if (centresAsync.isLoading && centres.isEmpty)
        const ListShimmerLoader(itemCount: 4, shrinkWrap: true)
      else if (centresAsync.hasError && centres.isEmpty)
        ErrorStateView(message: '${centresAsync.error}', onRetry: _refresh)
      else if (centres.isEmpty)
        const EmptyStateView(title: 'No diagnostic labs found', subtitle: 'Try another city or pull to refresh.')
      else if (rows.isEmpty && _live.length < 2)
        const EmptyStateView(title: 'No matches', subtitle: 'Try different filters or search.'),
    ];

    return Scaffold(
      backgroundColor: AppColors.listBackground,
      body: DsWash(
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () async => _refresh(),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                _pad(SliverList.list(children: [...head, ...body])),
                _pad(SliverList.builder(
                  itemCount: rows.length,
                  itemBuilder: (context, i) => Padding(padding: const EdgeInsets.only(bottom: 10), child: _row(rows[i])),
                )),
                _pad(SliverList.list(children: [
                  ...tail,
                  const SizedBox(height: 24),
                ])),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(LabListingRow row) {
    if (!row.isNetwork) return LabRowCard(centre: row.primary);
    final slug = labOrgSlug(row.primary);
    final savings = labSavingsCentre(row);
    return LabRowCard(
      centre: savings,
      title: row.title,
      area: '${row.branchCount} location${row.branchCount == 1 ? '' : 's'}',
      onTap: () => slug.isEmpty ? openLabCentre(context, row.primary) : context.push('/diagnostics/org/$slug'),
    );
  }

  Widget _pad(Widget sliver) => SliverPadding(padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen), sliver: sliver);
}

/// "Diagnostic brands".
final class LabBrandsScreen extends ConsumerWidget {
  const LabBrandsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(diagnosticCentresProvider);
    final city = ref.watch(selectedCityProvider);
    return DsScreen(
      title: 'Diagnostic brands',
      onRefresh: () async => ref.invalidate(diagnosticCentresProvider),
      children: [
        const DsPromo(title: 'Tests near you', subtitle: 'Compare partner lab centres', art: 'art_med'),
        const SizedBox(height: 10),
        ...async.when(
          loading: () => const [ListShimmerLoader(itemCount: 3, shrinkWrap: true)],
          error: (e, _) => [ErrorStateView(message: '$e', onRetry: () => ref.invalidate(diagnosticCentresProvider))],
          data: (centres) {
            final brands = labBrands(centres);
            if (brands.isEmpty) return [EmptyStateView(title: 'No diagnostic labs in ${city.name}')];
            final biggest = [...brands]..sort((a, b) => b.count.compareTo(a.count));
            return [
              DsGroup(children: [
                for (final (i, b) in brands.indexed)
                  DsRow(
                    icon: Icons.science_outlined,
                    tone: i.isOdd ? DsTone.green : DsTone.blue,
                    title: b.name,
                    subtitle: b.percent > 0 ? 'Packages up to ${formatPercent(b.percent)}% off' : '${b.count} centre${b.count == 1 ? '' : 's'}',
                    onTap: () => openLabBrand(context, b),
                  ),
              ]),
              DsLabel('Centres in ${city.name}'),
              DsStats([for (final b in biggest.take(3)) ('${b.count}', b.name.split(' ').first)]),
              const SizedBox(height: 10),
              DsGroup(children: [
                DsRow(
                  icon: AppIcons.location,
                  title: 'See them on the map',
                  subtitle: 'Switch to the Labs layer',
                  onTap: () {
                    ref.read(mapShowLabsProvider.notifier).state = true;
                    context.go(RoutePaths.map);
                  },
                ),
              ]),
            ];
          },
        ),
      ],
    );
  }
}

/// Branches of one lab brand.
final class DiagnosticOrgCentresScreen extends ConsumerStatefulWidget {
  const DiagnosticOrgCentresScreen({super.key, required this.slug, this.query = ''});
  final String slug;

  /// The search that led here, passed on to the branch that is opened.
  final String query;

  @override
  ConsumerState<DiagnosticOrgCentresScreen> createState() => _DiagnosticOrgCentresScreenState();
}

final class _DiagnosticOrgCentresScreenState extends ConsumerState<DiagnosticOrgCentresScreen> {
  final _search = TextEditingController();
  var _filters = const LabFilters();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(diagnosticOrgCentresProvider(widget.slug));
    ref.watch(localitiesProvider);
    final city = ref.watch(selectedCityProvider);
    void refresh() => ref.invalidate(diagnosticOrgCentresProvider(widget.slug));
    void back() => context.canPop() ? context.pop() : context.go(RoutePaths.diagnostics);
    final data = async.valueOrNull;
    final name = '${data?.org['name'] ?? ''}'.trim();
    final pos = ref.watch(userPositionProvider).valueOrNull;
    // Nearest branch first once the phone's position is known (unless a sort was picked).
    final filtered = data == null ? const <Map<String, dynamic>>[] : _filterCentres(data.centres, _search.text.trim(), _filters, city.name);
    final rows = _filters.sortKey.isEmpty ? nearestFirst(filtered, pos) : filtered;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) back();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: OverlapProfile(
          title: name.isEmpty ? 'Lab locations' : name,
          header: PhotoHero(
            imageUrl: (data?.centres ?? const <Map<String, dynamic>>[]).map((c) => entityImageUrl(c).isNotEmpty ? entityImageUrl(c) : (labImageUrl(c) ?? '')).firstWhere((u) => u.isNotEmpty, orElse: () => ''),
            title: name.isEmpty ? 'Lab locations' : name,
            place: data == null || data.centres.isEmpty ? '' : '${data.centres.length} branch${data.centres.length == 1 ? '' : 'es'} in ${city.name}',
            placeholderIcon: Icons.science_outlined,
          ),
          headerHeight: photoHeroHeight(context),
          onBack: back,
          onRefresh: () async => refresh(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, 28),
              sliver: SliverMainAxisGroup(slivers: [
                SliverList.list(children: [
                  if (async.isLoading && data == null) const ListShimmerLoader(shrinkWrap: true),
                  if (async.hasError && data == null) ErrorStateView(message: '${async.error}', onRetry: refresh),
                  if (data != null) ...[
                    if (data.centres.length > 1)
                      SearchBox(
                        controller: _search,
                        hint: 'Search branch, area, address',
                        onChanged: (_) => setState(() {}),
                        buttonIcon: Icons.tune_rounded,
                        buttonLabel: 'Filter branches',
                        badge: _filters.active,
                        onButton: () async {
                          final next = await showLabFilterSheet(context, ref, _filters);
                          if (next != null && mounted) setState(() => _filters = next);
                        },
                      ),
                    PartTitle(
                      city.name,
                      subtitle: '${rows.length} branch${rows.length == 1 ? '' : 'es'}',
                      onTap: () => showCityPickerSheet(context, ref, onChanged: refresh),
                      top: 14,
                    ),
                    if (data.centres.isEmpty)
                      EmptyStateView(title: 'No locations in ${city.name}', actionLabel: 'Change city', onAction: () => showCityPickerSheet(context, ref, onChanged: refresh))
                    else if (rows.isEmpty)
                      const EmptyStateView(title: 'No matching branches'),
                  ],
                ]),
                SliverList.builder(
                  itemCount: rows.length,
                  itemBuilder: (context, i) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: LabRowCard(
                      centre: rows[i],
                      title: labArea(rows[i]).isEmpty ? labCentreName(rows[i]) : labArea(rows[i]),
                      area: [if (pos != null) awayLabel(kmFrom(pos, rows[i])), '${rows[i]['address'] ?? ''}'.trim()].where((e) => e != null && e.isNotEmpty).join(' · '),
                      onTap: () => openLabCentre(context, rows[i], q: widget.query),
                    ),
                  ),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}
