import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:medislashapk/shared/widgets/entity_widgets.dart' show NearbyFallbackNotice;
import 'package:medislashapk/core/cart/cart_providers.dart';
import 'package:medislashapk/core/location/selected_city_provider.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_icons.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/labs/data/diagnostic_centre_pricing.dart';
import 'package:medislashapk/features/labs/data/lab_catalog_logic.dart';
import 'package:medislashapk/features/labs/data/lab_offerings_logic.dart';
import 'package:medislashapk/features/labs/presentation/lab_centre_screen.dart';
import 'package:medislashapk/features/labs/presentation/lab_list_screens.dart';
import 'package:medislashapk/features/labs/presentation/lab_widgets.dart';
import 'package:medislashapk/features/labs/presentation/labs_screens.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';

/// A centre whose price list is being shown. [key] is its id or slug.
typedef LabAt = ({String key, Map<String, dynamic> centre});

/// The first brand of the city; its price list backs the test screens.
final featuredLabProvider = FutureProvider<LabAt?>((ref) async {
  final centres = await ref.watch(diagnosticCentresProvider.future);
  if (centres.isEmpty) return null;
  final first = interleaveLabs(centres).first;
  final key = diagnosticCentreRouteSegment(first);
  final detail = await ref.watch(diagnosticCentreDetailProvider(key).future);
  return (key: key, centre: detail.isEmpty ? first : detail);
});

const _commonTerms = ['hba1c', 'tsh', 'complete blood count', 'lipid profile', 'vitamin d3', 'liver function'];

/// The basic version of a test is the cheapest priced match.
Map<String, dynamic>? _plainest(LabOfferingsPage page) {
  Map<String, dynamic>? best;
  var price = double.infinity;
  for (final t in page.items) {
    final p = getCentreTestPricingDisplay(t).offerLab;
    if (p > 0 && p < price) {
      best = t;
      price = p;
    }
  }
  return best ?? page.items.firstOrNull;
}

/// Everyday tests with this centre's prices (looked up by name).
final commonTestsProvider = FutureProvider.family<List<Map<String, dynamic>>, String>((ref, centreKey) async {
  final found = await Future.wait([
    for (final term in _commonTerms)
      ref.watch(centreTestsProvider(CentreTestsQuery(centreId: centreKey, search: term)).future).then(_plainest).catchError((_) => null),
  ]);
  final seen = <String>{};
  return [
    for (final t in found)
      if (t != null && seen.add('${t['test_id'] ?? t['id']}')) t,
  ];
});

dynamic _centreIdOf(LabAt at) => at.centre['id'] ?? at.key;

Future<void> _toggleTest(BuildContext context, WidgetRef ref, Map<String, dynamic> t, LabAt at) async {
  final id = t['test_id'] ?? t['id'];
  if (inLabCart(ref.read(diagnosticsCartProvider), id: id, centreId: _centreIdOf(at))) {
    await ref.read(diagnosticsCartProvider.notifier).remove(id);
    return;
  }
  await addToLabCart(
    context,
    ref,
    item: labTestCartItem(t, at.centre, _centreIdOf(at)),
    centreName: entityTitle(at.centre),
    signupRedirect: RoutePaths.labTests,
    appointmentOnly: labVisitBookingOnly(at.centre),
  );
}

String _priceOf(Map<String, dynamic> t) {
  final p = getCentreTestPricingDisplay(t).offerLab;
  return p > 0 ? inr(p) : 'Price on request';
}

void _openTest(BuildContext context, Map<String, dynamic> t, LabAt at) => context.push('/lab-test/${t['test_id'] ?? t['id']}?centre=${at.key}');

/// "Common tests" block of the Labs tab.
final class CommonTests extends ConsumerWidget {
  const CommonTests({super.key, required this.title, required this.onSeeAll});

  final String title;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final at = ref.watch(featuredLabProvider).valueOrNull;
    if (at == null) return const SizedBox.shrink();
    final tests = ref.watch(commonTestsProvider(at.key)).valueOrNull ?? const <Map<String, dynamic>>[];
    if (tests.isEmpty) return const SizedBox.shrink();
    final cart = ref.watch(diagnosticsCartProvider);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PartTitle(title, action: 'See all', onAction: onSeeAll, top: 12),
      for (final (i, t) in tests.take(4).indexed)
        DsListRow(
          leading: QuietTile(Icons.science_outlined, green: i.isOdd),
          title: niceTestName(testDisplayName(t)),
          subtitle: '${_priceOf(t)} · ${labTitle(at.centre)}',
          onTap: () => _openTest(context, t, at),
          trailing: AddChip(
            added: inLabCart(cart, id: t['test_id'] ?? t['id'], centreId: _centreIdOf(at)),
            name: niceTestName(testDisplayName(t)),
            onTap: () => _toggleTest(context, ref, t, at),
          ),
        ),
    ]);
  }
}

/// Group rows "name / lab · price / Add".
final class _TestGroup extends ConsumerWidget {
  const _TestGroup({required this.tests, required this.at});

  final List<Map<String, dynamic>> tests;
  final LabAt at;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(diagnosticsCartProvider);
    return DsGroup(children: [
      for (final t in tests)
        DsRow(
          title: niceTestName(testDisplayName(t)),
          subtitle: '${labTitle(at.centre)} · ${_priceOf(t)}',
          onTap: () => _openTest(context, t, at),
          trailing: AddChip(
            link: true,
            added: inLabCart(cart, id: t['test_id'] ?? t['id'], centreId: _centreIdOf(at)),
            name: niceTestName(testDisplayName(t)),
            onTap: () => _toggleTest(context, ref, t, at),
          ),
        ),
    ]);
  }
}

const _chips = {'All': '', 'Blood': 'blood', 'Diabetes': 'glucose', 'Thyroid': 'thyroid'};
const _needs = {'Fever': 'dengue', 'Heart': 'lipid', 'Diabetes': 'glucose', 'Thyroid': 'thyroid', 'Kidney': 'creatinine', 'Liver': 'liver', 'Vitamins': 'vitamin'};

/// "Lab tests": one centre's price list with search.
final class LabTestsScreen extends ConsumerStatefulWidget {
  const LabTestsScreen({super.key, this.initialQuery});

  final String? initialQuery;

  @override
  ConsumerState<LabTestsScreen> createState() => _LabTestsScreenState();
}

final class _LabTestsScreenState extends ConsumerState<LabTestsScreen> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  String _chip = 'All';
  String _need = '';
  String _term = '';
  int _page = 1;
  bool _full = false;
  int _typing = 0;

  @override
  void initState() {
    super.initState();
    final q = widget.initialQuery?.trim() ?? '';
    if (q.isEmpty) return;
    final chip = _chips.keys.where((k) => k.toLowerCase() == q.toLowerCase()).firstOrNull;
    if (chip != null) {
      _chip = chip;
      _term = _chips[chip]!;
    } else {
      _search.text = q;
      _term = q;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _typed(String v) {
    final ticket = ++_typing;
    Future<void>.delayed(const Duration(milliseconds: 350), () {
      if (!mounted || ticket != _typing) return;
      setState(() {
        _term = v.trim();
        _chip = 'All';
        _need = '';
        _page = 1;
      });
    });
  }

  void _pick(String chip, String need, String term) {
    _typing++;
    _search.clear();
    setState(() {
      _chip = chip;
      _need = need;
      _term = term;
      _page = 1;
    });
    if (_scroll.hasClients) _scroll.animateTo(0, duration: AppMotion.standard, curve: AppMotion.curve);
  }

  @override
  Widget build(BuildContext context) {
    final featured = ref.watch(featuredLabProvider);
    final at = featured.valueOrNull;
    final city = ref.watch(selectedCityProvider);
    final centres = ref.watch(diagnosticCentresProvider).valueOrNull ?? const <Map<String, dynamic>>[];
    final all = at == null ? null : ref.watch(centreTestsProvider(CentreTestsQuery(centreId: at.key)));
    final total = all?.valueOrNull?.total ?? 0;
    final browsingCommon = _term.isEmpty && !_full;
    final common = at != null && browsingCommon ? ref.watch(commonTestsProvider(at.key)) : null;
    final query = at == null ? null : CentreTestsQuery(centreId: at.key, page: _page, search: _term);
    final results = query == null || browsingCommon ? null : ref.watch(centreTestsProvider(query));
    final cartCount = ref.watch(labCartCountProvider);

    List<Widget> listing() {
      if (at == null) {
        if (featured.isLoading) return const [ListShimmerLoader(itemCount: 5, shrinkWrap: true)];
        if (featured.hasError) return [ErrorStateView(message: '${featured.error}', onRetry: () => ref.invalidate(featuredLabProvider))];
        return [EmptyStateView(title: 'No lab tests in ${city.name}')];
      }
      if (browsingCommon) {
        return common!.when(
          loading: () => const [ListShimmerLoader(itemCount: 5, shrinkWrap: true)],
          error: (e, _) => [ErrorStateView(message: '$e', onRetry: () => ref.invalidate(commonTestsProvider(at.key)))],
          data: (tests) {
            final shown = tests.isNotEmpty ? tests : (all?.valueOrNull?.items ?? const <Map<String, dynamic>>[]);
            if (shown.isEmpty) return [const EmptyStateView(title: 'No lab tests found')];
            return [
              _TestGroup(tests: shown, at: at),
              if (total > shown.length) TextButton(onPressed: () => setState(() => _full = true), child: Text('Show all ${_count(total)} tests')),
            ];
          },
        );
      }
      return results!.when(
        loading: () => const [ListShimmerLoader(itemCount: 5, shrinkWrap: true)],
        error: (e, _) => [ErrorStateView(message: '$e', onRetry: () => ref.invalidate(centreTestsProvider(query!)))],
        data: (page) => page.items.isEmpty
            ? [const EmptyStateView(title: 'No lab tests found', subtitle: 'Try another name or code.')]
            : [
                if (page.notice != null && page.notice!.isNotEmpty) NearbyFallbackNotice(page.notice!, padding: const EdgeInsets.only(bottom: 8)),
                _TestGroup(tests: page.items, at: at),
                if (page.lastPage > 1) Pager(page: page.currentPage, last: page.lastPage, onPage: (p) => setState(() => _page = p)),
              ],
      );
    }

    return DsScreen(
      title: 'Lab tests',
      controller: _scroll,
      onBack: () => context.canPop() ? context.pop() : context.go(RoutePaths.diagnostics),
      actions: [
        TextButton(
          onPressed: () => context.push(RoutePaths.diagnosticsCart),
          child: Text(cartCount > 0 ? 'Cart ($cartCount)' : 'Cart', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        ),
      ],
      onRefresh: () async {
        ref.invalidate(featuredLabProvider);
        ref.invalidate(centreTestsProvider);
      },
      children: [
        if (at != null) CartFromOtherLab(centreId: _centreIdOf(at), labName: entityTitle(at.centre)),
        SearchBox(controller: _search, hint: total > 0 ? 'Search ${_count(total)} tests' : 'Search tests', flat: true, slim: true, onChanged: _typed, onSubmitted: (v) {
          final w = v.trim();
          if (w.length >= 2) context.push('${RoutePaths.labSearch}?q=${Uri.encodeQueryComponent(w)}');
        }),
        if (_term.trim().length >= 2) ...[
          const SizedBox(height: 10),
          DsGroup(children: [
            DsRow(
              icon: Icons.place_outlined,
              tone: DsTone.green,
              title: 'Find labs offering "${_term.trim()}"',
              subtitle: 'Compare price and distance across labs',
              onTap: () => context.push('${RoutePaths.labSearch}?q=${Uri.encodeQueryComponent(_term.trim())}'),
            ),
          ]),
        ],
        if (at != null) Padding(padding: const EdgeInsets.fromLTRB(4, 8, 0, 0), child: Text('Prices at ${entityTitle(at.centre)}', style: TextStyle(color: AppColors.textMuted, fontSize: 12.5))),
        const SizedBox(height: 12),
        ChipStrip(labels: _chips.keys.toList(), selected: _need.isEmpty && (_chip != 'All' || _term.isEmpty) ? _chip : '', onTap: (l) => _pick(l, '', _chips[l]!)),
        const SizedBox(height: 12),
        ...listing(),
        const DsLabel('Browse by need'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final n in _needs.keys) DsChoice(label: n, selected: _need == n, onTap: () => _pick('All', n, _needs[n]!)),
        ]),
        if (centres.isNotEmpty) ...[
          const DsLabel('Lab brands'),
          DsGroup(children: [
            for (final (i, b) in (labBrands(centres)..sort((a, b) => b.count.compareTo(a.count))).take(3).indexed)
              DsRow(
                icon: Icons.science_outlined,
                tone: i.isOdd ? DsTone.green : DsTone.blue,
                title: b.name,
                subtitle: b.count > 1 ? '${b.count} centres in ${city.name}' : (labArea(b.hero).isEmpty ? city.name : labArea(b.hero)),
                onTap: () => openLabBrand(context, b),
              ),
          ]),
          Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: () => context.push(RoutePaths.diagnosticBrands), child: const Text('All lab brands'))),
        ],
      ],
    );
  }
}

String _count(int n) => inr(n).substring(1);

/// A test with the price at one centre.
final labTestOfferProvider = FutureProvider.family<({Map<String, dynamic> info, LabAt? at, Map<String, dynamic>? row}), (String, String?)>((ref, key) async {
  final (testId, centreKey) = key;
  var info = await ref.watch(diagnosticTestDetailProvider(testId).future).catchError((_) => <String, dynamic>{});
  if (info.isEmpty) info = await ref.watch(labTestCatalogDetailProvider(testId).future);

  LabAt? at;
  if (centreKey != null && centreKey.isNotEmpty) {
    final c = await ref.watch(diagnosticCentreDetailProvider(centreKey).future);
    if (c.isNotEmpty) at = (key: centreKey, centre: c);
  }
  at ??= await ref.watch(featuredLabProvider.future).catchError((_) => null);
  if (at == null) return (info: info, at: null, row: null);

  for (final term in ['${info['test_code'] ?? ''}', '${info['test_name'] ?? info['name'] ?? info['title'] ?? ''}']) {
    if (term.trim().isEmpty) continue;
    final page = await ref.watch(centreTestsProvider(CentreTestsQuery(centreId: at.key, search: term.trim())).future);
    for (final t in page.items) {
      if ('${t['test_id'] ?? t['id']}' == testId) return (info: info, at: at, row: t);
    }
  }
  return (info: info, at: at, row: null);
});

String _plain(dynamic raw) {
  final t = '${raw ?? ''}'.replaceAll(RegExp(r'<[^>]*>'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  return t == 'null' ? '' : t;
}

final class LabTestDetailScreen extends ConsumerWidget {
  const LabTestDetailScreen({super.key, required this.testId, this.centreId});

  final String testId;
  final String? centreId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (testId, centreId);
    final offer = ref.watch(labTestOfferProvider(key));
    final data = offer.valueOrNull;
    void back() => context.canPop() ? context.pop() : context.go(RoutePaths.labTests);
    if (data == null) {
      return DsScreen(title: 'Test', onBack: back, children: [
        if (offer.hasError) ErrorStateView(message: '${offer.error}', onRetry: () => ref.invalidate(labTestOfferProvider(key))) else const ListShimmerLoader(shrinkWrap: true),
      ]);
    }
    final info = data.info;
    final row = data.row;
    final at = data.at;
    final raw = '${info['test_name'] ?? info['name'] ?? info['title'] ?? (row == null ? '' : testDisplayName(row))}'.trim();
    if (raw.isEmpty) return DsScreen(title: 'Test', onBack: back, children: const [EmptyStateView(title: 'Test not found', icon: Icons.search_off)]);
    final name = niceTestName(raw);
    final short = name.replaceAll(RegExp(r'\s*[\(\[].*$'), '').trim();
    final cart = ref.watch(diagnosticsCartProvider);
    final added = row != null && at != null && inLabCart(cart, id: row['test_id'] ?? row['id'], centreId: _centreIdOf(at));
    final price = row == null ? 0.0 : getCentreTestPricingDisplay(row).offerLab;
    final strike = row == null ? 0.0 : (getCentreTestDiscountDisplayMeta(row).strikeListLabVisit ?? 0);
    final description = _plain(info['description'] ?? info['details']);
    final sample = _plain(info['sample_type']);
    final preparation = _plain(info['preparation_instructions']);
    final duration = _plain(info['test_duration']);
    final fasting = info['fasting_required'] == true || info['fasting_required'] == 1;
    final category = info['category'] is Map ? '${(info['category'] as Map)['name'] ?? ''}' : _plain(info['lab_cat_title']);
    final home = at != null && labHomeCollection(at.centre);
    final others = at == null ? const <Map<String, dynamic>>[] : (ref.watch(commonTestsProvider(at.key)).valueOrNull ?? const []).where((t) => '${t['test_id'] ?? t['id']}' != testId).take(3).toList();
    final where = at == null ? '' : [labTitle(at.centre), labArea(at.centre)].where((e) => e.isNotEmpty).join(', ');

    return DsScreen(
      title: short.isEmpty || short.length > 26 ? 'Lab test' : short,
      onBack: back,
      bottom: row == null || at == null
          ? DsButton('Find a lab', onPressed: () => context.go(RoutePaths.diagnostics))
          : DsButton(
              added ? 'View cart' : 'Add to cart',
              kind: DsButtonKind.success,
              onPressed: () => added ? context.push(RoutePaths.diagnosticsCart) : _toggleTest(context, ref, row, at),
            ),
      children: [
        DsGradientPanel(
          padding: const EdgeInsets.fromLTRB(19, 23, 19, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text.rich(TextSpan(children: [
              TextSpan(text: price > 0 ? inr(price) : (row == null ? 'Price varies by lab' : 'Price on request'), style: TextStyle(fontSize: price > 0 ? 36 : 19, height: 1.15, fontWeight: FontWeight.w700)),
              if (strike > price && price > 0) TextSpan(text: '  ${inr(strike)}', style: const TextStyle(fontSize: 14, decoration: TextDecoration.lineThrough, decorationColor: Colors.white)),
            ])),
            if (row != null && at != null) Text(labTitle(at.centre), style: const TextStyle(fontSize: 12.5)),
          ]),
        ),
        // The catalogue sometimes repeats the preparation line as the description.
        if (description.isNotEmpty && description != preparation) ...[
          const DsLabel('About this test'),
          DsCard(radius: 20, padding: const EdgeInsets.all(15), child: Text(description, style: TextStyle(color: AppColors.textPrimary, fontSize: 12.5, height: 1.5))),
        ],
        const DsLabel('Details'),
        DsGroup(children: [
          if (sample.isNotEmpty) DsRow(title: 'Sample', trailing: RowValue(sample)),
          if (sample.isEmpty && category.isNotEmpty) DsRow(title: 'Category', trailing: RowValue(category)),
          DsRow(title: 'Collection', trailing: RowValue(home ? 'Home or lab' : 'At the lab')),
          if (fasting) const DsRow(title: 'Fasting', trailing: RowValue('Required')),
          if (duration.isNotEmpty) DsRow(title: 'Time taken', trailing: RowValue(duration)),
          const DsRow(title: 'Report', trailing: RowValue('Shared by the lab')),
        ]),
        if (preparation.isNotEmpty) ...[
          const DsLabel('How to prepare'),
          DsCard(radius: 20, padding: const EdgeInsets.all(15), child: Text(preparation, style: TextStyle(color: AppColors.textPrimary, fontSize: 12.5, height: 1.5))),
        ],
        const DsLabel('What happens next'),
        DsSteps([
          ('Add to cart', home ? 'Choose home or centre' : 'Tests from one centre'),
          const ('Pick a time', 'A slot that suits you'),
          const ('Give the sample', 'Share your collection code'),
          const ('Get the report', 'It appears with your order'),
        ]),
        if (others.isNotEmpty && at != null) ...[
          const DsLabel('Other common tests'),
          _TestGroup(tests: others, at: at),
        ],
        if (at != null && row != null) ...[
          const DsLabel('Where'),
          DsGroup(children: [DsRow(icon: AppIcons.hospital, title: where, subtitle: 'View centre', onTap: () => context.push('/diagnostics/centres/${at.key}'))]),
        ],
        const DsFootnote('Follow any instructions the lab gives you before the sample.'),
      ],
    );
  }
}
