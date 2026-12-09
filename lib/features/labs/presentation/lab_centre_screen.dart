import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:medislashapk/shared/widgets/entity_widgets.dart' show NearbyFallbackNotice;
import 'package:medislashapk/core/cart/cart_providers.dart';
import 'package:medislashapk/core/location/selected_city_provider.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_icons.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/labs/data/diagnostic_centre_pricing.dart';
import 'package:medislashapk/features/labs/data/lab_catalog_logic.dart';
import 'package:medislashapk/features/labs/data/lab_offerings_logic.dart';
import 'package:medislashapk/features/labs/presentation/lab_widgets.dart';
import 'package:medislashapk/features/labs/presentation/labs_screens.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/shared/widgets/design/overlap_profile.dart';

const _collapsed = 3;

/// One lab centre: tests and packages, where it is and how to give the sample.
final class DiagnosticCentreDetailScreen extends ConsumerStatefulWidget {
  const DiagnosticCentreDetailScreen({super.key, required this.centreId, this.query = ''});
  final String centreId;

  /// The search that led here: the test list opens already filtered to it.
  final String query;

  @override
  ConsumerState<DiagnosticCentreDetailScreen> createState() => _DiagnosticCentreDetailScreenState();
}

final class _DiagnosticCentreDetailScreenState extends ConsumerState<DiagnosticCentreDetailScreen> {
  int _tab = 0; // 0 tests, 1 packages
  final _search = TextEditingController();
  String _debouncedSearch = '';
  String _category = '';
  String _sort = 'name_asc';
  int _page = 1;
  bool _expanded = false;
  bool _debounceScheduled = false;


  @override
  void initState() {
    super.initState();
    _search.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _search.removeListener(_onSearchChanged);
    _search.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    if (_debounceScheduled) return;
    _debounceScheduled = true;
    Future<void>.delayed(const Duration(milliseconds: 350), () {
      _debounceScheduled = false;
      if (!mounted) return;
      final next = _search.text.trim();
      if (next == _debouncedSearch) return;
      setState(() {
        _debouncedSearch = next;
        _page = 1;
      });
    });
  }

  void _setTab(int tab) {
    if (_tab == tab) return;
    setState(() {
      _tab = tab;
      _page = 1;
      _expanded = false;
      _category = '';
      _sort = 'name_asc';
      _search.clear();
      _debouncedSearch = '';
    });
  }

  /// What the patient searched for, pinned above the rest of this lab's list ("Best match for “hba1c”").
  List<Widget> _bestMatch(Map<String, dynamic> centre, List<CartItem> cart) {
    final q = widget.query.trim();
    if (q.length < 2) return const [];
    final tests = ref.watch(centreTestsProvider(CentreTestsQuery(centreId: widget.centreId, search: q))).valueOrNull?.items ?? const <Map<String, dynamic>>[];
    final packages = ref.watch(centrePackagesProvider(CentrePackagesQuery(centreId: widget.centreId, search: q))).valueOrNull?.items ?? const <Map<String, dynamic>>[];
    if (tests.isEmpty && packages.isEmpty) return const [];
    return [
      DsLabel('Best match for “$q”', top: 0),
      for (final (i, t) in tests.take(4).indexed) _testRow(t, i, centre, cart),
      for (final (i, p) in packages.take(3).indexed) _packageRow(p, i, centre, cart),
      const SizedBox(height: 12),
    ];
  }

  /// Prefer numeric centre id (website parity); fall back to route segment.
  dynamic _resolvedCentreId(Map<String, dynamic> centre) => centre['id'] ?? centre['diagnostic_centre_id'] ?? widget.centreId;

  Future<void> _add(CartItem item, Map<String, dynamic> centre) => addToLabCart(
        context,
        ref,
        item: item,
        centreName: entityTitle(centre),
        signupRedirect: '/diagnostics/centres/${widget.centreId}',
        appointmentOnly: labVisitBookingOnly(centre),
      );

  void _remove(dynamic id) => ref.read(diagnosticsCartProvider.notifier).remove(id);

  Future<void> _directions(Map<String, dynamic> centre) async {
    final lat = centre['latitude'] ?? centre['lat'];
    final lng = centre['longitude'] ?? centre['lng'];
    final address = '${centre['address'] ?? ''}'.trim();
    final uri = lat != null && lng != null
        ? Uri.parse('https://www.google.com/maps?q=$lat,$lng')
        : Uri.parse('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent('${entityTitle(centre)} $address')}');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _filterSheet(List<String> categories) => showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (ctx) => ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.75),
          child: StatefulBuilder(builder: (ctx, set) {
            void apply(VoidCallback change) {
              setState(() {
                change();
                _page = 1;
                _expanded = true;
              });
              set(() {});
            }

            return ListView(shrinkWrap: true, padding: EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, 16 + MediaQuery.viewPaddingOf(ctx).bottom), children: [
              const DsLabel('Sort', top: 0),
              DsGroup(children: [
                for (final s in const [('name_asc', 'Name A-Z'), ('name_desc', 'Name Z-A'), ('price_asc', 'Price: low to high'), ('price_desc', 'Price: high to low')])
                  DsRow(title: s.$2, selected: _sort == s.$1, onTap: () => apply(() => _sort = s.$1)),
              ]),
              if (categories.isNotEmpty) ...[
                const DsLabel('Category'),
                DsGroup(children: [
                  DsRow(title: 'All categories', selected: _category.isEmpty, onTap: () => apply(() => _category = '')),
                  for (final c in categories) DsRow(title: c, selected: _category == c, onTap: () => apply(() => _category = c)),
                ]),
              ],
            ]);
          }),
        ),
      );

  Widget _testRow(Map<String, dynamic> t, int i, Map<String, dynamic> centre, List<CartItem> cart) {
    final id = t['test_id'] ?? t['id'];
    final added = inLabCart(cart, id: id, centreId: _resolvedCentreId(centre));
    final pricing = getCentreTestPricingDisplay(t);
    final strike = getCentreTestDiscountDisplayMeta(t).strikeListLabVisit ?? 0;
    final name = niceTestName(testDisplayName(t));
    return _OfferRow(
      leading: QuietTile(Icons.science_outlined, green: i.isEven),
      title: name,
      price: pricing.offerLab > 0 ? inr(pricing.offerLab) : 'Price on request',
      strike: strike > pricing.offerLab && pricing.offerLab > 0 ? inr(strike) : null,
      note: (pricing.homeOffer ?? 0) > 0 && labHomeCollection(centre) && pricing.homeOffer != pricing.offerLab ? 'Home ${inr(pricing.homeOffer!)}' : null,
      onTap: () => context.push('/lab-test/$id?centre=${widget.centreId}'),
      trailing: AddChip(added: added, name: name, onTap: () => added ? _remove(id) : _add(labTestCartItem(t, centre, _resolvedCentreId(centre)), centre)),
    );
  }

  Widget _packageRow(Map<String, dynamic> p, int i, Map<String, dynamic> centre, List<CartItem> cart) {
    final id = p['package_id'] ?? p['id'];
    final added = inLabCart(cart, id: id, isPackage: true, centreId: _resolvedCentreId(centre));
    final pp = getCentrePackagePatientPrices(p);
    final dm = getCentrePackageDiscountDisplayMeta(p);
    final strike = dm.strikeListLabVisit ?? 0;
    final count = packageIncludedItemCount(p);
    final name = packageDisplayName(p);
    return _OfferRow(
      leading: QuietTile(Icons.inventory_2_outlined, green: i.isEven),
      title: name,
      price: pp.labVisit > 0 ? inr(pp.labVisit) : 'Price on request',
      strike: strike > pp.labVisit && pp.labVisit > 0 ? inr(strike) : null,
      note: [
        if (dm.discountBadgePct != null) '${dm.discountBadgePct}% off',
        if (count > 0) '$count items',
        if (pp.homeCollection > 0 && labHomeCollection(centre) && pp.homeCollection != pp.labVisit) 'Home ${inr(pp.homeCollection)}',
      ].join(' · '),
      onTap: () => showPackageIncludedSheet(context, p),
      trailing: AddChip(added: added, name: name, onTap: () => added ? _remove(id) : _add(labPackageCartItem(p, centre, _resolvedCentreId(centre)), centre)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(diagnosticCentreDetailProvider(widget.centreId));
    final cart = ref.watch(diagnosticsCartProvider);
    void back() => context.canPop() ? context.pop() : context.go(RoutePaths.diagnostics);
    void refresh() {
      ref.invalidate(diagnosticCentreDetailProvider(widget.centreId));
      ref.invalidate(centreTestsProvider);
      ref.invalidate(centrePackagesProvider);
    }

    final centre = detail.valueOrNull;
    if (centre == null || centre.isEmpty) {
      return DsScreen(
        title: 'Lab',
        onBack: back,
        children: [
          if (detail.isLoading)
            const ListShimmerLoader(shrinkWrap: true)
          else if (detail.hasError)
            ErrorStateView(message: '${detail.error}', onRetry: refresh)
          else
            const EmptyStateView(title: 'Lab not found', icon: Icons.search_off),
        ],
      );
    }

    final appointmentOnly = labVisitBookingOnly(centre);
    final homeOk = labHomeCollection(centre);
    final brand = labTitle(centre);
    final area = labArea(centre);
    final savings = labDiscountBadges(centre);
    final percent = labPercent(centre);
    final address = '${centre['address'] ?? ''}'.replaceAll(RegExp(r'\s*\n\s*'), ' ').replaceAll(RegExp(r'[,\s]+$'), '').trim();
    final cityCentres = ref.watch(diagnosticCentresProvider).valueOrNull ?? const <Map<String, dynamic>>[];
    final cityName = ref.watch(diagnosticCentreCityProvider(centre));
    final cartTotal = ref.watch(diagnosticsCartTotalProvider);
    final description = '${centre['description'] ?? ''}'.trim();
    final phone = '${centre['contact_no'] ?? ''}'.trim();

    final testsQuery = CentreTestsQuery(centreId: widget.centreId, page: _page, search: _debouncedSearch, category: _category, sort: _sort);
    final packagesQuery = CentrePackagesQuery(centreId: widget.centreId, page: _page, search: _debouncedSearch, category: _category, sort: _sort);
    final offerings = _tab == 0 ? ref.watch(centreTestsProvider(testsQuery)) : ref.watch(centrePackagesProvider(packagesQuery));
    final page = offerings.valueOrNull;
    final searching = _debouncedSearch.isNotEmpty;
    final showAll = _expanded || searching;

    final offeringWidgets = <Widget>[
      ...offerings.when(
        loading: () => const [Padding(padding: EdgeInsets.symmetric(vertical: 8), child: ListShimmerLoader(itemCount: 3, shrinkWrap: true))],
        error: (e, _) => [
          ErrorStateView(message: '$e', onRetry: () => _tab == 0 ? ref.invalidate(centreTestsProvider(testsQuery)) : ref.invalidate(centrePackagesProvider(packagesQuery))),
        ],
        data: (page) {
          if (page.items.isEmpty) {
            return [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Text(
                  _tab == 0
                      ? (appointmentOnly ? 'No tests listed online for this branch.' : 'No tests match your search or filters.')
                      : (appointmentOnly ? 'No packages listed online for this branch.' : 'No health packages available at this lab.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textMuted),
                ),
              ),
            ];
          }
          final items = showAll ? page.items : page.items.take(_collapsed).toList();
          return [
            if (page.notice != null && page.notice!.isNotEmpty) NearbyFallbackNotice(page.notice!, padding: const EdgeInsets.only(bottom: 8)),
            for (final (i, item) in items.indexed) _tab == 0 ? _testRow(item, i, centre, cart) : _packageRow(item, i, centre, cart),
            if (!showAll && page.total > items.length)
              TextButton(onPressed: () => setState(() => _expanded = true), child: Text('Show all ${inr(page.total).substring(1)} ${_tab == 0 ? 'tests' : 'packages'}')),
            if (showAll && page.lastPage > 1) Pager(page: page.currentPage, last: page.lastPage, onPage: (p) => setState(() => _page = p)),
          ];
        },
      ),
    ];

    final photo = entityImageUrl(centre).isNotEmpty ? entityImageUrl(centre) : (labImageUrl(centre) ?? '');

    return Scaffold(
      backgroundColor: AppColors.background,
      bottomNavigationBar: cart.isEmpty
          ? null
          : DsBottomArea(
              child: DsButton(
                '${appointmentOnly ? 'View visit list' : 'View cart'} · ${inr(cartTotal)}',
                kind: DsButtonKind.success,
                onPressed: () => context.push(RoutePaths.diagnosticsCart),
              ),
            ),
      body: OverlapProfile(
        title: brand,
        header: PhotoHero(
          imageUrl: photo,
          title: brand,
          place: [area, cityName].where((e) => e.isNotEmpty && e != brand).toSet().join(', '),
          pill: percent > 0 ? '${formatPercent(percent)}% off packages' : null,
          pillIcon: Icons.local_offer_outlined,
          placeholderIcon: Icons.science_outlined,
        ),
        headerHeight: photoHeroHeight(context),
        onBack: back,
        actions: [
          OverlapButton(
            tooltip: 'Cart',
            icon: Icons.shopping_bag_outlined,
            badge: cart.isEmpty ? null : '${ref.watch(labCartCountProvider)}',
            onPressed: () => context.push(RoutePaths.diagnosticsCart),
          ),
        ],
        onRefresh: () async => refresh(),
        slivers: [
          overlapBox(Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, 28),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ..._bestMatch(centre, cart),
        CartFromOtherLab(centreId: _resolvedCentreId(centre), labName: entityTitle(centre)),
        SearchBox(
          controller: _search,
          hint: _tab == 0 ? 'Search tests' : 'Search packages',
          flat: true,
          buttonIcon: Icons.tune_rounded,
          buttonLabel: 'Sort and category',
          badge: _category.isNotEmpty || _sort != 'name_asc',
          onButton: () => _filterSheet(page?.categoryOptions ?? const []),
        ),
        const SizedBox(height: 10),
        DsSegmented<int>(segments: const {0: 'Tests', 1: 'Packages'}, value: _tab, onChanged: _setTab),
        if (_category.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Align(alignment: Alignment.centerLeft, child: InputChip(label: Text(_category), onDeleted: () => setState(() => _category = ''))),
          ),
        const SizedBox(height: 2),
        ...offeringWidgets,
        const DsLabel('Visit the centre'),
        MapPreview(onTap: () => _directions(centre), icon: AppIcons.lab, lat: centre['latitude'] ?? centre['lat'], lng: centre['longitude'] ?? centre['lng'], query: address.isEmpty ? '' : '$brand, $address'),
        const SizedBox(height: 10),
        DsGroup(children: [
          DsRow(icon: AppIcons.location, title: brand, subtitle: address.isEmpty ? 'Get directions' : address, onTap: () => _directions(centre)),
          if (phone.isNotEmpty) DsRow(icon: AppIcons.phone, tone: DsTone.green, title: phone, subtitle: 'Call the centre', onTap: () => launchUrl(Uri(scheme: 'tel', path: phone.split(',').first.replaceAll(RegExp(r'[^0-9+]'), '')))),
        ]),
        const DsLabel('Savings here'),
        DsStats([
          if (percent > 0) ('${formatPercent(percent)}%', 'off packages'),
          if (cityCentres.isNotEmpty) ('${cityCentres.length}', 'partner centres'),
          (homeOk ? '2' : '1', homeOk ? 'ways to give sample' : 'way to give sample'),
        ]),
        if (savings.any((b) => !b.highlight)) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [for (final b in savings.where((b) => !b.highlight)) DsPill('${b.label} off')]),
        ],
        const DsLabel('How would you like it?'),
        DsGroup(children: [
          if (homeOk) const DsRow(icon: AppIcons.home, title: 'Home collection', subtitle: 'A collector comes to you'),
          DsRow(icon: AppIcons.hospital, tone: DsTone.green, title: 'At the centre', subtitle: appointmentOnly ? 'Book a visit time' : 'Walk in at your chosen time'),
        ]),
        if (description.isNotEmpty) ...[
          const DsLabel('About'),
          DsCard(radius: 20, padding: const EdgeInsets.all(14), child: Text(description, style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, height: 1.45))),
        ],
            ]),
          )),
        ],
      ),
    );
  }
}

/// City of a centre, taken from the centre itself or the selected city when it matches.
final diagnosticCentreCityProvider = Provider.family<String, Map<String, dynamic>>((ref, centre) {
  final city = centre['city'];
  if (city is Map) return '${city['title'] ?? city['name'] ?? ''}';
  final selected = ref.watch(selectedCityProvider);
  return '${centre['city_id']}' == '${selected.id}' ? selected.name : '';
});

/// "‹ 1 of 12 ›"
final class Pager extends StatelessWidget {
  const Pager({super.key, required this.page, required this.last, required this.onPage});

  final int page;
  final int last;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        IconButton(tooltip: 'Previous page', onPressed: page > 1 ? () => onPage(page - 1) : null, icon: const Icon(Icons.chevron_left_rounded)),
        Text('$page of $last', style: TextStyle(color: AppColors.textMuted, fontSize: 13, fontWeight: FontWeight.w600)),
        IconButton(tooltip: 'Next page', onPressed: page < last ? () => onPage(page + 1) : null, icon: const Icon(Icons.chevron_right_rounded)),
      ]);
}

final class _OfferRow extends StatelessWidget {
  const _OfferRow({required this.leading, required this.title, required this.price, required this.trailing, required this.onTap, this.strike, this.note});

  final Widget leading;
  final String title;
  final String price;
  final String? strike;
  final String? note;
  final Widget trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: AppColors.textMuted, fontSize: 12.5, height: 1.4);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
        child: Row(children: [
          leading,
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textPrimary, fontSize: 15.5, height: 1.42, fontWeight: FontWeight.w700, letterSpacing: -0.25)),
              Text.rich(TextSpan(children: [
                TextSpan(text: price),
                if (strike != null) TextSpan(text: '  $strike', style: const TextStyle(decoration: TextDecoration.lineThrough)),
              ]), style: muted),
              if (note != null && note!.isNotEmpty) Text(note!, style: muted),
            ]),
          ),
          const SizedBox(width: 8),
          trailing,
        ]),
      ),
    );
  }
}

Future<void> showPackageIncludedSheet(
  BuildContext context,
  Map<String, dynamic> package,
) {
  final outline = packageIncludedOutline(package);
  final linked = packageLinkedTests(package);
  final desc = _stripHtml(packageDescriptionHtml(package));
  final instructions = packageInstructions(package);
  final title = packageDisplayName(package);

  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        builder: (context, scrollController) {
          return ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              if (packageCategoryLabel(package).isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  packageCategoryLabel(package),
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              if (desc.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  'About this package',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 6),
                Text(desc, style: const TextStyle(height: 1.4)),
              ],
              if (outline.isNotEmpty) ...[
                for (final section in outline) ...[
                  const SizedBox(height: 16),
                  Text(
                    '${section.title}${section.lines.isNotEmpty ? ' (${section.lines.length})' : ''}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (var i = 0; i < section.lines.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 22,
                            height: 22,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColors.primaryBlue.withValues(
                                alpha: 0.12,
                              ),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Text(
                              '${i + 1}',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryBlue,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              section.lines[i],
                              style: const TextStyle(
                                height: 1.3,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ] else if (linked.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  'Tests included (${linked.length})',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < linked.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.primaryBlue.withValues(
                              alpha: 0.12,
                            ),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Text(
                            '${i + 1}',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryBlue,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            (linked[i]['test_name'] ??
                                    linked[i]['name'] ??
                                    'Test')
                                .toString(),
                            style: const TextStyle(
                              height: 1.3,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ] else ...[
                const SizedBox(height: 16),
                Text(
                  'Included items are not listed for this package yet.',
                  style: TextStyle(color: AppColors.textMuted),
                ),
              ],
              if (instructions.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  'Preparation & instructions',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.warning,
                  ),
                ),
                const SizedBox(height: 6),
                Text(instructions, style: const TextStyle(height: 1.4)),
              ],
            ],
          );
        },
      );
    },
  );
}

String _stripHtml(String html) {
  if (html.isEmpty) return '';
  return html
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</p>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<[^>]*>'), '')
      .replaceAll('&amp;', '&')
      .replaceAll('&nbsp;', ' ')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}

