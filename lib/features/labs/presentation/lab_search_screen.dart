import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:medislashapk/core/cart/cart_providers.dart';
import 'package:medislashapk/core/location/user_position.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/labs/data/diagnostic_centre_pricing.dart';
import 'package:medislashapk/features/labs/data/lab_catalog_logic.dart';
import 'package:medislashapk/features/labs/data/lab_coupon.dart' show rupees;
import 'package:medislashapk/features/labs/data/lab_offerings_logic.dart';
import 'package:medislashapk/features/labs/data/lab_search.dart';
import 'package:medislashapk/features/labs/presentation/lab_cart_bar.dart';
import 'package:medislashapk/features/labs/presentation/lab_widgets.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/care_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';

const _kinds = ['All', 'Tests', 'Packages'];
const _sorts = {'nearest': 'Nearest', 'price': 'Cheapest', 'discount': 'Best discount'};

/// Labs that offer a test or package: the nearest branch of each brand, with its price and an Add button.
/// Opening a lab continues the same search there ("Best match" at the top of its page).
final class LabSearchScreen extends ConsumerStatefulWidget {
  const LabSearchScreen({super.key, this.query = ''});

  final String query;

  @override
  ConsumerState<LabSearchScreen> createState() => _LabSearchScreenState();
}

final class _LabSearchScreenState extends ConsumerState<LabSearchScreen> {
  late final _controller = TextEditingController(text: widget.query);
  late String _q = widget.query.trim();
  String _kind = 'All';
  String _sort = 'nearest';
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  /// Results follow the typing, a moment after the last key; the keyboard's Search key shows them at once.
  void _typed(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () {
      if (mounted) setState(() => _q = v.trim());
    });
  }

  void _submit(String v) {
    _debounce?.cancel();
    FocusScope.of(context).unfocus();
    setState(() => _q = v.trim());
  }

  @override
  Widget build(BuildContext context) {
    final async = _q.length < 2 ? null : ref.watch(labSearchProvider(_q));
    final all = async?.valueOrNull ?? const <LabSearchHit>[];
    final shown = sortLabHits([
      for (final h in all)
        if (_kind == 'All' || (_kind == 'Tests' && h.hasTests) || (_kind == 'Packages' && h.hasPackages)) h,
    ], _sort);
    final located = ref.watch(userPositionProvider).valueOrNull != null;

    return DsScreen(
      title: 'Find labs',
      onBack: () => context.canPop() ? context.pop() : context.go(RoutePaths.diagnostics),
      bottom: const LabCartBar(),
      children: [
        SearchBox(controller: _controller, hint: 'Test, package or health check', onChanged: _typed, onSubmitted: _submit, flat: true),
        const SizedBox(height: 12),
        ChipStrip(labels: _kinds, selected: _kind, onTap: (l) => setState(() => _kind = l)),
        const SizedBox(height: 8),
        ChipStrip(labels: _sorts.values.toList(), selected: _sorts[_sort]!, onTap: (l) => setState(() => _sort = _sorts.entries.firstWhere((e) => e.value == l).key)),
        const SizedBox(height: 14),
        if (_q.length < 2)
          const EmptyStateView(title: 'Search a test', subtitle: 'Try HbA1c, thyroid, full body checkup or vitamin D.')
        else if (async!.isLoading && all.isEmpty)
          const ListShimmerLoader(itemCount: 4, shrinkWrap: true)
        else if (shown.isEmpty)
          EmptyStateView(title: 'No lab offers "$_q"', subtitle: 'Check the spelling, or try a shorter name.')
        else ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 10, left: 2),
            child: Text(
              '${shown.length} lab${shown.length == 1 ? '' : 's'} offer "$_q"${located || _sort != 'nearest' ? '' : ' · turn on location to see distance'}',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ),
          for (final h in shown) LabHitCard(hit: h, query: _q),
        ],
        const SizedBox(height: 70),
      ],
    );
  }
}

final class LabHitCard extends ConsumerWidget {
  const LabHitCard({super.key, required this.hit, required this.query});

  final LabSearchHit hit;
  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = hit.centre;
    final org = labOrganisationName(c);
    final area = labArea(c);
    final away = awayLabel(hit.km);
    final matches = <Widget>[
      for (final t in hit.tests.take(2)) _MatchRow(item: t, centre: c, package: false),
      for (final p in hit.packages.take(2)) _MatchRow(item: p, centre: c, package: true),
    ];
    final extra = hit.tests.length + hit.packages.length - (hit.tests.take(2).length + hit.packages.take(2).length);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: DsCard(
        radius: 22,
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          LabRowCard(
            centre: c,
            title: org.isEmpty ? labCentreName(c) : org,
            area: [if (away != null) away, area, if (hit.branches > 1) '${hit.branches} branches'].where((e) => e.isNotEmpty).join(' · '),
            onTap: () => openLabCentre(context, c, q: query),
          ),
          const Divider(height: 14),
          ...matches,
          if (extra > 0)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(onPressed: () => openLabCentre(context, c, q: query), child: Text('+$extra more at this lab')),
            ),
          if (hit.branches > 1 && hit.orgSlug.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => context.push('/diagnostics/org/${hit.orgSlug}?q=${Uri.encodeQueryComponent(query)}'),
                child: Text('See all ${hit.branches} branches, nearest first'),
              ),
            ),
        ]),
      ),
    );
  }
}

/// One matching test or package at this lab: name, price (with the list price struck through) and Add.
final class _MatchRow extends ConsumerWidget {
  const _MatchRow({required this.item, required this.centre, required this.package});

  final Map<String, dynamic> item;
  final Map<String, dynamic> centre;
  final bool package;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final centreId = centre['id'] ?? diagnosticCentreKey(centre);
    final id = package ? (item['package_id'] ?? item['id']) : (item['test_id'] ?? item['id']);
    final cart = ref.watch(diagnosticsCartProvider);
    final added = inLabCart(cart, id: id, isPackage: package, centreId: centreId);
    final price = package ? getCentrePackagePatientPrices(item).labVisit : getCentreTestPricingDisplay(item).offerLab;
    final strike = package ? getCentrePackageDiscountDisplayMeta(item).strikeListLabVisit : getCentreTestDiscountDisplayMeta(item).strikeListLabVisit;
    final name = package ? packageDisplayName(item) : niceTestName('${item['test_name'] ?? item['name'] ?? ''}');
    Future<void> toggle() async {
      if (added) {
        await ref.read(diagnosticsCartProvider.notifier).remove(id);
        return;
      }
      await addToLabCart(
        context,
        ref,
        item: package ? labPackageCartItem(item, centre, centreId) : labTestCartItem(item, centre, centreId),
        centreName: entityTitle(centre),
        signupRedirect: RoutePaths.diagnostics,
        appointmentOnly: labVisitBookingOnly(centre),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
      child: Row(children: [
        Icon(package ? Icons.inventory_2_outlined : Icons.science_outlined, size: 20, color: AppColors.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textPrimary, fontSize: 14, fontWeight: FontWeight.w700, height: 1.25)),
            Text.rich(TextSpan(children: [
              if (price > 0) TextSpan(text: rupees(price), style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w800)) else const TextSpan(text: 'Price on request'),
              if (strike != null && strike > price && price > 0) TextSpan(text: '  ${rupees(strike)}', style: TextStyle(color: AppColors.textMuted, decoration: TextDecoration.lineThrough)),
              if (package) TextSpan(text: '  Package', style: TextStyle(color: AppColors.textMuted)),
            ]), style: const TextStyle(fontSize: 13)),
          ]),
        ),
        const SizedBox(width: 8),
        FilledButton.tonal(
          onPressed: price > 0 || added ? toggle : null,
          style: FilledButton.styleFrom(minimumSize: const Size(72, 38), padding: const EdgeInsets.symmetric(horizontal: 14)),
          child: Text(added ? 'Added' : 'Add'),
        ),
      ]),
    );
  }
}

/// Key used for the centre's cart id when the row has no numeric id.
String diagnosticCentreKey(Map<String, dynamic> c) => '${c['diagnostic_centre_id'] ?? c['slug'] ?? ''}';


/// Labs that offer what is being typed, shown under the search box as the patient types (the top few, nearest first).
final class LiveLabResults extends ConsumerWidget {
  const LiveLabResults({super.key, required this.query, this.max = 5});

  final String query;
  final int max;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final q = query.trim();
    if (q.length < 2) return const SizedBox.shrink();
    final async = ref.watch(labSearchProvider(q));
    final hits = sortLabHits(async.valueOrNull ?? const <LabSearchHit>[], 'nearest');
    if (async.isLoading && hits.isEmpty) return const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: ListShimmerLoader(itemCount: 2, shrinkWrap: true));
    if (hits.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text('No lab offers "$q" yet. Check the spelling or try a shorter name.', style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(left: 2, bottom: 10),
        child: Text('${hits.length} lab${hits.length == 1 ? '' : 's'} offer "$q"', style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, fontWeight: FontWeight.w600)),
      ),
      for (final h in hits.take(max)) LabHitCard(hit: h, query: q),
      if (hits.length > max)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(onPressed: () => context.push('${RoutePaths.labSearch}?q=${Uri.encodeQueryComponent(q)}'), child: Text('See all ${hits.length} labs')),
        ),
    ]);
  }
}
