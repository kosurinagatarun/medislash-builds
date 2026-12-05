import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:medislashapk/core/api/nearby_fallback.dart';
import 'package:medislashapk/core/location/selected_city_provider.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/book/data/book_providers.dart';
import 'package:medislashapk/features/book/data/doctor_catalog_logic.dart';
import 'package:medislashapk/shared/utils/city_picker.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/entity_widgets.dart';
import 'package:medislashapk/features/book/presentation/doctor_cards.dart';
import 'package:medislashapk/features/book/presentation/doctor_comparison.dart';
import 'package:medislashapk/features/book/presentation/doctor_filters_sheet.dart';
import 'package:medislashapk/features/book/presentation/doctor_list_view.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';

export 'package:medislashapk/features/book/data/book_providers.dart';
export 'package:medislashapk/features/book/presentation/department_catalog_screens.dart';
export 'package:medislashapk/features/book/presentation/hospital_screens.dart' show HospitalOrgScreen, HospitalsScreen, hospitalOrgLocationsProvider;

const _kDoctorPageSize = 24;

final class DoctorsScreen extends ConsumerStatefulWidget {
  const DoctorsScreen({super.key});

  @override
  ConsumerState<DoctorsScreen> createState() => _DoctorsScreenState();
}

final class _DoctorsScreenState extends ConsumerState<DoctorsScreen> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  DoctorCatalogFilters _filters = const DoctorCatalogFilters();
  String _sortKey = 'experience-desc';

  /// False until the user picks a sort; nearby-fallback rows stay nearest-first until then.
  bool _sortChosen = false;
  String _query = '';

  /// Slower-settling copy of [_query] used only to ask the server for nearby results.
  String _nearbyQuery = '';
  int _visibleCount = _kDoctorPageSize;
  Timer? _searchDebounce;
  Timer? _nearbyDebounce;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _nearbyDebounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.pixels < _scroll.position.maxScrollExtent - 480)
      return;
    setState(() => _visibleCount += _kDoctorPageSize);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 220), () {
      if (!mounted) return;
      setState(() {
        _query = value;
        _visibleCount = _kDoctorPageSize;
      });
    });
    _nearbyDebounce?.cancel();
    _nearbyDebounce = Timer(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      setState(() => _nearbyQuery = value.trim());
    });
  }

  void _resetPaging() => _visibleCount = _kDoctorPageSize;

  Future<void> _openFilters({
    required List<Map<String, dynamic>> departments,
    required List<Map<String, dynamic>> doctors,
  }) async {
    final result = await showDoctorFilters(
      context,
      initial: _filters,
      departments: departments,
      doctors: doctors,
      sortKey: _sortKey,
    );
    if (result != null && mounted) {
      setState(() {
        _filters = result.filters;
        if (result.sortKey != _sortKey) {
          _sortKey = result.sortKey;
          _sortChosen = true;
        }
        _resetPaging();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final doctorsAsync = ref.watch(doctorsProvider);
    final departmentsAsync = ref.watch(departmentsProvider);
    final city = ref.watch(selectedCityProvider);
    final departments =
        departmentsAsync.valueOrNull ?? const <Map<String, dynamic>>[];

    // While the whole city catalog downloads, show the first page of doctors.
    // Searching and filtering wait for the full list so nothing is missed.
    final canShowFirstPage = !doctorsAsync.hasValue &&
        doctorsAsync.isLoading &&
        _query.trim().isEmpty &&
        _filters.activeCount == 0 &&
        _sortKey == 'experience-desc';
    final firstPage =
        canShowFirstPage ? ref.watch(doctorsFirstPageProvider).valueOrNull : null;
    final partial = firstPage != null && firstPage.isNotEmpty;
    final shownAsync = partial
        ? AsyncValue<List<Map<String, dynamic>>>.data(firstPage)
        : doctorsAsync;

    // Local catalog search first; ask the server only when it finds nothing for a text query.
    final catalog = shownAsync.valueOrNull;
    var filtered = const <Map<String, dynamic>>[];
    NearbyFallback? nearby;
    var nearbyPending = false;
    if (catalog != null) {
      filtered = filterAndSortDoctors(
        doctors: catalog,
        query: _query,
        filters: _filters,
        sortKey: _sortKey,
      );
      final nearText = _query.trim();
      if (filtered.isEmpty && catalog.isNotEmpty && nearText.length >= 2) {
        if (_nearbyQuery != nearText) {
          nearbyPending = true;
        } else {
          final near = ref.watch(doctorSearchFallbackProvider(nearText));
          nearbyPending = near.isLoading;
          nearby = near.valueOrNull?.fallback;
          if (nearby != null) {
            // Rows are already the closest to the searched area: no text filter, keep their order.
            filtered = filterAndSortDoctors(
              doctors: near.requireValue.rows,
              query: '',
              filters: _filters,
              sortKey: _sortKey,
              keepOrder: !_sortChosen,
            );
          }
        }
      }
    }
    final showNearestSort = nearby != null && !_sortChosen;

    final comparing = ref.watch(doctorComparisonProvider).isNotEmpty;
    final layout = ref.watch(doctorLayoutProvider);
    final shown = filtered.take(_visibleCount).toList();
    final hasMore = shown.length < filtered.length;
    final total = catalog?.length ?? 0;
    final sortLabel = showNearestSort
        ? 'Nearest first'
        : doctorSortOptions.firstWhere((o) => o.$1 == _sortKey, orElse: () => doctorSortOptions.first).$2;

    void apply(DoctorCatalogFilters next) => setState(() {
          _filters = next;
          _resetPaging();
        });
    void toggleType(String code) {
      final types = [..._filters.appointmentTypes];
      types.contains(code) ? types.remove(code) : types.add(code);
      apply(_filters.copyWith(appointmentTypes: types));
    }

    Widget message(Widget child) => SliverToBoxAdapter(child: child);

    final List<Widget> results = shownAsync.when(
      loading: () => [message(const _DoctorsSkeleton())],
      error: (e, _) => [message(ErrorStateView(message: e.toString(), onRetry: () => ref.invalidate(doctorsProvider)))],
      data: (doctors) {
        if (doctors.isEmpty) {
          return [message(EmptyStateView(title: 'No doctors in ${city.name}', subtitle: 'Try another city or pull to refresh.'))];
        }
        if (filtered.isEmpty && nearbyPending) {
          return [message(const Padding(padding: EdgeInsets.all(AppSpacing.screen), child: LinearProgressIndicator()))];
        }
        if (filtered.isEmpty) {
          return [
            message(EmptyStateView(
              title: 'No matches',
              subtitle: 'Try different filters or search.',
              actionLabel: _filters.activeCount > 0 ? 'Clear filters' : null,
              onAction: _filters.activeCount > 0 ? () => apply(const DoctorCatalogFilters()) : null,
            )),
          ];
        }
        final near = nearby;
        return [
          if (near != null) message(NearbyFallbackNotice(near.notice('doctors'))),
          SliverDoctors(doctors: shown, noteFor: near?.distanceLabel),
          if (hasMore)
            message(const Padding(
              padding: EdgeInsets.all(14),
              child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))),
            )),
        ];
      },
    );

    return Scaffold(
      backgroundColor: AppColors.listBackground,
      body: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 260,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [AppColors.primaryTint, AppColors.listBackground]),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: RefreshIndicator(
              color: AppColors.primary,
              onRefresh: () async => ref.invalidate(doctorsProvider),
              child: CustomScrollView(
                controller: _scroll,
                physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                slivers: [
                  SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 4, AppSpacing.screen, 0),
                          child: Row(
                            children: [
                              Expanded(
                                child: Semantics(
                                  header: true,
                                  child: Text('Doctors', style: TextStyle(color: AppColors.textPrimary, fontSize: 34, height: 1.15, fontWeight: FontWeight.w700, letterSpacing: -0.9)),
                                ),
                              ),
                              Semantics(
                                button: true,
                                label: 'City: ${city.name}. Change city',
                                excludeSemantics: true,
                                child: Material(
                                  color: AppColors.primaryTint,
                                  shape: const StadiumBorder(),
                                  clipBehavior: Clip.antiAlias,
                                  child: InkWell(
                                    onTap: () => showCityPickerSheet(context, ref, onChanged: () => ref.invalidate(doctorsProvider)),
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(minHeight: 32),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                                          Icon(Icons.location_on_outlined, size: 15, color: AppColors.primary),
                                          const SizedBox(width: 5),
                                          Text(city.name, style: TextStyle(color: AppColors.primary, fontSize: 12.5, fontWeight: FontWeight.w700)),
                                        ]),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                          child: Text(
                            partial || catalog == null ? 'Loading doctors in ${city.name}…' : '${_thousands(total)} in ${city.name}',
                            style: TextStyle(color: AppColors.textMuted, fontSize: 14),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 10, AppSpacing.screen, 10),
                          child: TextField(
                            controller: _search,
                            onChanged: _onSearchChanged,
                            textInputAction: TextInputAction.search,
                            decoration: InputDecoration(
                              hintText: 'Name, hospital, speciality',
                              hintStyle: TextStyle(color: AppColors.textMuted, fontSize: 15),
                              prefixIcon: Icon(Icons.search_rounded, color: AppColors.textMuted, size: 20),
                              prefixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                              filled: true,
                              fillColor: AppColors.surface,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(vertical: 10),
                              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(17), borderSide: BorderSide(color: AppColors.border)),
                              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(17), borderSide: BorderSide(color: AppColors.primary, width: 1.5)),
                            ),
                          ),
                        ),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                          child: Row(
                            children: [
                              _QuickChip(
                                label: 'Filters',
                                icon: Icons.tune_rounded,
                                count: _filters.activeCount,
                                onTap: doctorsAsync.hasValue ? () => _openFilters(departments: departments, doctors: doctorsAsync.requireValue) : null,
                              ),
                              _QuickChip(label: 'Discounts', selected: _filters.discountOnly, onTap: () => apply(_filters.copyWith(discountOnly: !_filters.discountOnly))),
                              if (catalog?.any((d) => visitDays(d).isNotEmpty) ?? false)
                                _QuickChip(label: 'Mon to Sat', selected: _filters.monToSat, onTap: () => apply(_filters.copyWith(monToSat: !_filters.monToSat))),
                              _QuickChip(label: 'Video call', selected: _filters.appointmentTypes.contains('2'), onTap: () => toggleType('2')),
                              _QuickChip(label: 'Home visit', selected: _filters.appointmentTypes.contains('4'), onTap: () => toggleType('4')),
                              _QuickChip(label: 'Taking bookings', selected: _filters.availableOnly, onTap: () => apply(_filters.copyWith(availableOnly: !_filters.availableOnly))),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 4, AppSpacing.screen, 3),
                          child: Row(
                            children: [
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: PopupMenuButton<String>(
                                    tooltip: 'Sort',
                                    onSelected: (v) => setState(() {
                                      _sortKey = v;
                                      _sortChosen = true;
                                      _resetPaging();
                                    }),
                                    itemBuilder: (_) => [
                                      for (final o in doctorSortOptions) CheckedPopupMenuItem(value: o.$1, checked: !showNearestSort && o.$1 == _sortKey, child: Text(o.$2)),
                                    ],
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 11),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Flexible(child: Text(_sentenceSort(sortLabel), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, fontWeight: FontWeight.w600))),
                                          Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: AppColors.textMuted),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () => context.push(RoutePaths.departments),
                                style: TextButton.styleFrom(minimumSize: const Size(48, 40), padding: const EdgeInsets.symmetric(horizontal: 7)),
                                child: const Text('Departments', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                              ),
                              const SizedBox(width: 4),
                              DoctorLayoutSwitch(layout: layout, onChanged: ref.read(doctorLayoutProvider.notifier).set),
                            ],
                          ),
                        ),
                        if (partial) const LinearProgressIndicator(minHeight: 2),
                      ],
                    ),
                  ),
                  ...results,
                  SliverToBoxAdapter(child: SizedBox(height: comparing ? 96 : 24)),
                ],
              ),
            ),
          ),
          const Positioned(left: 0, right: 0, bottom: 0, child: CompareBar()),
        ],
      ),
    );
  }
}

/// Quiet placeholders in the shape of the doctor rows while the list loads.
final class _DoctorsSkeleton extends StatelessWidget {
  const _DoctorsSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget bar(double width, double height) => Container(
          width: width,
          height: height,
          decoration: BoxDecoration(color: AppColors.tone(0xFFF0F2F6), borderRadius: BorderRadius.circular(8)),
        );
    return Semantics(
      label: 'Loading doctors',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
        child: Column(children: [
          for (var i = 0; i < 4; i++)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 13),
              decoration: BoxDecoration(border: i < 3 ? Border(bottom: BorderSide(color: AppColors.border)) : null),
              child: Row(children: [
                Container(width: 64, height: 72, decoration: BoxDecoration(color: AppColors.tone(0xFFF0F2F6), borderRadius: BorderRadius.circular(18))),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    FractionallySizedBox(widthFactor: 0.72, child: bar(double.infinity, 13)),
                    const SizedBox(height: 9),
                    FractionallySizedBox(widthFactor: 0.92, child: bar(double.infinity, 11)),
                    const SizedBox(height: 9),
                    FractionallySizedBox(widthFactor: 0.42, child: bar(double.infinity, 11)),
                  ]),
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}

final class _QuickChip extends StatelessWidget {
  const _QuickChip({required this.label, required this.onTap, this.selected = false, this.icon, this.count = 0});

  final String label;
  final VoidCallback? onTap;
  final bool selected;
  final IconData? icon;
  final int count;

  @override
  Widget build(BuildContext context) {
    final ink = selected ? Colors.white : AppColors.textPrimary;
    return Padding(
      padding: const EdgeInsets.only(right: 7),
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? AppColors.action : AppColors.surface,
          shape: StadiumBorder(side: BorderSide(color: selected ? AppColors.action : AppColors.border)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[Icon(icon, size: 16, color: ink), const SizedBox(width: 6)],
                  Text(label, style: TextStyle(color: ink, fontSize: 13, height: 1.3, fontWeight: FontWeight.w600)),
                  if (count > 0) ...[
                    const SizedBox(width: 6),
                    CircleAvatar(radius: 9, backgroundColor: AppColors.action, child: Text('$count', style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700))),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Experience (High to Low)" reads as "Experience, high to low".
String _sentenceSort(String label) => label.replaceFirstMapped(RegExp(r' \((.*)\)$'), (m) => ', ${m[1]!.toLowerCase()}');

String _thousands(int n) => n.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');

final class DepartmentScreen extends ConsumerStatefulWidget {
  const DepartmentScreen({super.key, required this.slug});
  final String slug;

  @override
  ConsumerState<DepartmentScreen> createState() => _DepartmentScreenState();
}

final class _DepartmentScreenState extends ConsumerState<DepartmentScreen> {
  final _search = TextEditingController();
  String _query = '';
  String _sortKey = 'experience-desc';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final department = ref.watch(departmentBySlugProvider(widget.slug));
    final doctorsAsync = ref.watch(departmentDoctorsProvider(widget.slug));
    final title = department.when(
      data: (d) => d == null ? 'Department' : entityTitle(d),
      loading: () => 'Department',
      error: (_, __) => 'Department',
    );

    final layout = ref.watch(doctorLayoutProvider);
    final comparing = ref.watch(doctorComparisonProvider).isNotEmpty;
    final all = doctorsAsync.valueOrNull ?? const <Map<String, dynamic>>[];
    final filtered = filterAndSortDoctors(doctors: all, query: _query, filters: const DoctorCatalogFilters(), sortKey: _sortKey);
    void retry() {
      ref.invalidate(departmentBySlugProvider(widget.slug));
      ref.invalidate(departmentDoctorsProvider(widget.slug));
    }

    return DsScreen(
      title: title,
      onRefresh: () async => retry(),
      body: Stack(
        children: [
          CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 6, AppSpacing.screen, 8),
                sliver: SliverToBoxAdapter(
                  child: Column(children: [
                    TextField(
                      controller: _search,
                      onChanged: (v) => setState(() => _query = v),
                      decoration: dsInput(hint: 'Search in $title', icon: Icons.search_rounded).copyWith(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 11),
                        prefixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                        hintStyle: TextStyle(color: AppColors.textMuted, fontSize: 14),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: PopupMenuButton<String>(
                            tooltip: 'Sort',
                            onSelected: (v) => setState(() => _sortKey = v),
                            itemBuilder: (_) => [for (final o in doctorSortOptions) CheckedPopupMenuItem(value: o.$1, checked: o.$1 == _sortKey, child: Text(o.$2))],
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                Text(doctorsAsync.hasValue ? '${filtered.length} doctor${filtered.length == 1 ? '' : 's'}' : 'Doctors', style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, fontWeight: FontWeight.w600)),
                                Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: AppColors.textMuted),
                              ]),
                            ),
                          ),
                        ),
                      ),
                      DoctorLayoutSwitch(layout: layout, onChanged: ref.read(doctorLayoutProvider.notifier).set),
                    ]),
                  ]),
                ),
              ),
              if (doctorsAsync.isLoading && all.isEmpty)
                const SliverToBoxAdapter(child: SizedBox(height: 520, child: _DoctorsSkeleton()))
              else if (doctorsAsync.hasError && all.isEmpty)
                SliverToBoxAdapter(child: ErrorStateView(message: doctorsAsync.error.toString(), onRetry: retry))
              else if (all.isEmpty)
                const SliverToBoxAdapter(child: EmptyStateView(title: 'No doctors in this department', icon: Icons.person_off_outlined))
              else if (filtered.isEmpty)
                const SliverToBoxAdapter(child: EmptyStateView(title: 'No matches', subtitle: 'Try a different search.', icon: Icons.search_off_rounded))
              else
                SliverDoctors(doctors: filtered),
              SliverToBoxAdapter(child: SizedBox(height: comparing ? 96 : 24)),
            ],
          ),
          const Positioned(left: 0, right: 0, bottom: 0, child: CompareBar()),
        ],
      ),
    );
  }
}
