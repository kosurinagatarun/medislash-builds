import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/api/nearby_fallback.dart';
import 'package:medislashapk/core/location/selected_city_provider.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/book/data/book_providers.dart';
import 'package:medislashapk/features/book/data/doctor_catalog_logic.dart';
import 'package:medislashapk/features/book/data/hospital_display_title.dart';
import 'package:medislashapk/features/labs/data/lab_catalog_logic.dart';
import 'package:medislashapk/features/labs/presentation/labs_screens.dart';
import 'package:medislashapk/shared/utils/fuzzy_match.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/features/book/presentation/doctor_cards.dart';
import 'package:medislashapk/features/search/presentation/search_results.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/shared/widgets/design/wash_page.dart';

final searchSuggestionsProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String>((ref, query) async {
  if (query.trim().length < 2) return const [];
  final city = ref.read(selectedCityProvider);
  final res = await ref.read(apiClientProvider).get(
        ApiEndpoints.siteSearchSuggestions,
        query: {
          'q': query.trim(),
          'city_id': '${city.id}',
          'limit': '20',
        },
        auth: false,
      );
  final map = res.mapData;
  final raw = map?['suggestions'] ?? map?['results'] ?? res.data;
  if (raw is List) {
    return [
      for (final item in raw)
        if (item is Map<String, dynamic>)
          item
        else if (item is Map)
          Map<String, dynamic>.from(item),
    ];
  }
  return res.listData;
});

String _suggestionTitle(Map<String, dynamic> item) =>
    entityTitle(item, keys: const ['label', 'title', 'name', 'query', 'f_name']);

String _suggestionTypeLabel(Map<String, dynamic> item) {
  final labeled = item['type_label']?.toString().trim();
  if (labeled != null && labeled.isNotEmpty) return labeled;
  final type = item['type']?.toString() ?? '';
  return switch (type) {
    'doctor' => 'Doctor',
    'department' => 'Department',
    'specialization' => 'Specialization',
    'clinic' || 'hospital' => 'Hospital',
    'diagnostic_centre' || 'lab' => 'Lab',
    'test' => 'Lab test',
    'package' => 'Health package',
    _ => type.isEmpty ? 'Suggestion' : type,
  };
}

bool _isBrowseSuggestion(Map<String, dynamic> item) {
  final type = item['type']?.toString() ?? '';
  return type == 'department' ||
      type == 'specialization' ||
      type == 'test' ||
      type == 'package';
}

/// Shortcuts offered under the search box.
const _popularSearches = ['Dentist', 'Skin specialist', 'Blood sugar test', 'Orthopaedics'];

const _recentKey = 'medislash_recent_searches';

final class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key, this.initialQuery});

  final String? initialQuery;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

final class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  Timer? _debounce;
  String _suggestionQuery = '';
  String _committedQuery = '';
  String? _departmentFilterId;
  String? _departmentFilterTitle;
  String _sortKey = 'experience-desc';

  /// False until the user picks a sort; nearby-fallback doctors stay nearest-first until then.
  bool _sortChosen = false;
  bool _showSuggestions = true;
  List<String> _recent = const [];

  @override
  void initState() {
    super.initState();
    final q = widget.initialQuery?.trim() ?? '';
    if (q.isNotEmpty) {
      _controller.text = q;
      _committedQuery = q;
      _suggestionQuery = q;
      _showSuggestions = false;
    }
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => _recent = p.getStringList(_recentKey) ?? const []);
    });
  }

  Future<void> _remember(String q) async {
    if (q.length < 2) return;
    final next = [q, for (final r in _recent) if (r.toLowerCase() != q.toLowerCase()) r].take(6).toList();
    setState(() => _recent = next);
    await (await SharedPreferences.getInstance()).setStringList(_recentKey, next);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 280), () {
      if (!mounted) return;
      setState(() {
        _suggestionQuery = value.trim();
        _showSuggestions = true;
      });
    });
    setState(() {});
  }

  void _commitFreeText([String? override]) {
    final q = (override ?? _controller.text).trim();
    _controller.value = TextEditingValue(
      text: q,
      selection: TextSelection.collapsed(offset: q.length),
    );
    _focus.unfocus();
    setState(() {
      _committedQuery = q;
      _suggestionQuery = q;
      _showSuggestions = false;
      _sortChosen = false;
      _departmentFilterId = null;
      _departmentFilterTitle = null;
    });
    _remember(q);
  }

  void _popular(String label) {
    if (label == 'Blood sugar test') {
      context.push(RoutePaths.labTests);
    } else {
      _commitFreeText(label);
    }
  }

  void _applyDepartment(Map<String, dynamic> item) {
    final id = item['id']?.toString() ?? item['department_id']?.toString();
    final title = _suggestionTitle(item);
    _controller.clear();
    _focus.unfocus();
    setState(() {
      _departmentFilterId = id;
      _departmentFilterTitle = title;
      _committedQuery = '';
      _suggestionQuery = '';
      _showSuggestions = false;
    });
  }

  void _applySpecialization(Map<String, dynamic> item) {
    final q = item['query']?.toString().trim().isNotEmpty == true
        ? item['query'].toString().trim()
        : _suggestionTitle(item);
    _commitFreeText(q);
  }

  /// '?q=word' for the search on screen, empty when there is none.
  String _carryQuery() {
    final q = _committedQuery.trim().isNotEmpty ? _committedQuery.trim() : (_departmentFilterTitle ?? '').trim();
    return q.length >= 2 ? '?q=${Uri.encodeQueryComponent(q)}' : '';
  }

  void _openSuggestion(Map<String, dynamic> item) {
    final type = item['type']?.toString() ?? '';
    if (type == 'department') {
      _applyDepartment(item);
      return;
    }
    if (type == 'specialization') {
      _applySpecialization(item);
      return;
    }
    if (_isBrowseSuggestion(item)) {
      final q = item['query']?.toString().trim().isNotEmpty == true
          ? item['query'].toString().trim()
          : _suggestionTitle(item);
      // A test or package: show the labs that offer it, not a list of doctors.
      if (type == 'test' || type == 'package') {
        _remember(q);
        context.push('${RoutePaths.labSearch}?q=${Uri.encodeQueryComponent(q)}');
        return;
      }
      _commitFreeText(q);
      return;
    }

    final path = item['path']?.toString() ?? item['url']?.toString() ?? '';
    final typed = _controller.text.trim();
    // Hospitals, labs and their networks open with the word that was searched, so the page can lead with it.
    final carry = typed.length >= 2 && type != 'doctor' ? '${path.contains('?') ? '&' : '?'}q=${Uri.encodeQueryComponent(typed)}' : '';
    if (path.startsWith('/')) {
      context.push('$path$carry');
      return;
    }
    switch (type) {
      case 'doctor':
        context.push('/doctor/${doctorRouteSegment(item)}');
      case 'diagnostic_centre':
      case 'lab':
        context.push('/diagnostics/centres/${diagnosticCentreRouteSegment(item)}$carry');
      case 'clinic':
      case 'hospital':
        final name = Uri.encodeComponent(
          entityTitle(item, keys: const ['label', 'title', 'name', 'f_name']),
        );
        context.push('/hospital/$name/${clinicRouteSegment(item)}$carry');
      default:
        final fallback = item['query']?.toString() ?? _suggestionTitle(item);
        if (fallback.trim().isNotEmpty) _commitFreeText(fallback.trim());
    }
  }

  bool get _hasResultsContext =>
      _committedQuery.trim().length >= 2 ||
      (_departmentFilterId != null && _departmentFilterId!.isNotEmpty);

  List<Map<String, dynamic>> _filterDoctors(List<Map<String, dynamic>> doctors) {
    var list = filterAndSortDoctors(
      doctors: doctors,
      query: _committedQuery,
      filters: DoctorCatalogFilters(
        departmentIds: [
          if (_departmentFilterId != null && _departmentFilterId!.isNotEmpty) _departmentFilterId!,
        ],
      ),
      sortKey: _sortKey,
    );
    // Suggestions may carry a department id that doctors store only as name — fall back to title match.
    if (_departmentFilterId != null &&
        _departmentFilterTitle != null &&
        list.isEmpty &&
        doctors.isNotEmpty) {
      final needle = _departmentFilterTitle!.toLowerCase();
      list = filterAndSortDoctors(
        doctors: doctors.where((d) {
          final hay = [
            d['department_name']?.toString() ?? '',
            d['department']?.toString() ?? '',
            d['specialization']?.toString() ?? '',
          ].join(' ').toLowerCase();
          return hay.contains(needle);
        }).toList(),
        query: _committedQuery,
        filters: const DoctorCatalogFilters(),
        sortKey: _sortKey,
      );
    }
    return list;
  }

  List<Map<String, dynamic>> _filterClinics(List<Map<String, dynamic>> clinics) {
    final q = _committedQuery.trim().toLowerCase();
    if (q.length < 2) return const [];
    return [
      for (final c in clinics)
        if ([
          hospitalBranchDisplayTitle(c),
          hospitalAddressLine(c) ?? '',
          hospitalAreaLine(c) ?? '',
          c['organisation_name']?.toString() ?? '',
        ].join(' ').toLowerCase().contains(q))
          c,
    ];
  }

  List<Map<String, dynamic>> _filterLabs(List<Map<String, dynamic>> centres) {
    final q = _committedQuery.trim().toLowerCase();
    if (q.length < 2) return const [];
    String hayOf(Map<String, dynamic> c) => [
          labCentreName(c),
          c['area']?.toString() ?? '',
          c['address']?.toString() ?? '',
          labOrganisation(c)?['name']?.toString() ?? '',
        ].join(' ').toLowerCase();
    final exact = [
      for (final c in centres)
        if (hayOf(c).contains(q)) c,
    ];
    if (exact.isNotEmpty || q.length < 4) return exact;
    // Nothing matched exactly: forgive small spelling mistakes ("vijya" -> "Vijaya").
    return [
      for (final c in centres)
        if (fuzzyMatches(hayOf(c), q)) c,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final typing = _controller.text.trim();
    final suggestKey = _suggestionQuery;
    final suggestions = ref.watch(searchSuggestionsProvider(suggestKey));
    final showSuggestPanel = _showSuggestions && typing.length >= 2 && (_focus.hasFocus || !_hasResultsContext);

    // Local catalog search first; ask the server only when it finds nothing for a text query.
    final showResults = _hasResultsContext && !showSuggestPanel;
    final doctorCatalog = showResults ? ref.watch(doctorsProvider) : null;
    final clinicCatalog = showResults ? ref.watch(clinicsProvider) : null;
    var doctors = showResults ? _filterDoctors(doctorCatalog!.valueOrNull ?? const []) : const <Map<String, dynamic>>[];
    final clinics = showResults ? _filterClinics(clinicCatalog!.valueOrNull ?? const []) : const <Map<String, dynamic>>[];
    final nearbyText = _committedQuery.trim();
    final nearbyEligible = showResults && nearbyText.length >= 2 && (_departmentFilterId ?? '').isEmpty;
    final doctorNear = nearbyEligible && doctors.isEmpty && (doctorCatalog!.valueOrNull?.isNotEmpty ?? false)
        ? ref.watch(doctorSearchFallbackProvider(nearbyText))
        : null;
    final clinicNear = nearbyEligible && clinics.isEmpty && (clinicCatalog!.valueOrNull?.isNotEmpty ?? false)
        ? ref.watch(clinicSearchFallbackProvider(nearbyText))
        : null;
    final doctorFallback = doctorNear?.valueOrNull?.fallback;
    final clinicFallback = clinicNear?.valueOrNull?.fallback;
    if (doctorFallback != null) {
      // Rows are already the closest to the searched area; do not text-filter or re-sort them.
      doctors = filterAndSortDoctors(
        doctors: doctorNear!.requireValue.rows,
        query: '',
        filters: const DoctorCatalogFilters(),
        sortKey: _sortKey,
        keepOrder: !_sortChosen,
      );
    }
    final showNearestSort = doctorFallback != null && !_sortChosen;

    final extras = <Widget>[
      const DsLabel('Popular searches'),
      SearchChips(labels: _popularSearches, onTap: _popular),
    ];
    final recent = <Widget>[
      if (_recent.isNotEmpty) ...[
        const DsLabel('Recent', top: 17),
        SearchChips(labels: _recent, onTap: _commitFreeText),
      ],
    ];

    return WashPage(
      title: 'Search',
      onBack: () => dsGoBack(context),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 3, AppSpacing.screen, 4),
            child: TextField(
              controller: _controller,
              focusNode: _focus,
              autofocus: (widget.initialQuery ?? '').isEmpty,
              textInputAction: TextInputAction.search,
              onChanged: _onQueryChanged,
              onTap: () => setState(() => _showSuggestions = true),
              onSubmitted: _commitFreeText,
              style: TextStyle(color: AppColors.textPrimary, fontSize: 14, fontWeight: FontWeight.w700),
              decoration: dsInput(
                hint: 'Doctors, hospitals, tests',
                icon: Icons.search_rounded,
                suffix: _controller.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear',
                        icon: Icon(Icons.close_rounded, size: 19, color: AppColors.textMuted),
                        onPressed: () {
                          _controller.clear();
                          setState(() {
                            _committedQuery = '';
                            _suggestionQuery = '';
                            _departmentFilterId = null;
                            _departmentFilterTitle = null;
                            _showSuggestions = true;
                          });
                        },
                      ),
              ).copyWith(
                // A search in force keeps the blue ring.
                enabledBorder: _controller.text.isEmpty
                    ? null
                    : OutlineInputBorder(borderRadius: BorderRadius.circular(17), borderSide: BorderSide(color: AppColors.action, width: 1.5)),
              ),
            ),
          ),
          Expanded(
            child: showSuggestPanel
                ? suggestions.when(
                    loading: () => const ListShimmerLoader(itemCount: 4),
                    error: (e, _) => ErrorStateView(message: e.toString()),
                    data: (allItems) {
                      // Pharmacy and medicine suggestions are not part of the app.
                      final items = [
                        for (final e in allItems)
                          if (!const {'pharmacy', 'medicine'}.contains(e['type']?.toString())) e,
                      ];
                      return ListView(
                        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 4, AppSpacing.screen, 24),
                        children: [
                          DsLabel(items.isEmpty ? 'No suggestions' : 'Suggestions', top: 10),
                          DsGroup(children: [
                            for (final item in items)
                              DsRow(
                                icon: _iconForType(item['type']?.toString()),
                                title: _suggestionTitle(item),
                                subtitle: _suggestionTypeLabel(item),
                                onTap: () => _openSuggestion(item),
                              ),
                            DsRow(
                              icon: Icons.search_rounded,
                              tone: DsTone.green,
                              title: 'Search all results for “$typing”',
                              subtitle: 'Doctors, hospitals and labs',
                              onTap: () => _commitFreeText(),
                            ),
                          ]),
                        ],
                      );
                    },
                  )
                : _hasResultsContext
                    ? _ResultsBody(
                        key: ValueKey('$_committedQuery/$_departmentFilterId'),
                        doctors: doctors,
                        clinics: clinicFallback != null ? clinicNear!.requireValue.rows : clinics,
                        doctorFallback: doctorFallback,
                        clinicFallback: clinicFallback,
                        doctorsFallbackLoading: doctorNear?.isLoading ?? false,
                        clinicsFallbackLoading: clinicNear?.isLoading ?? false,
                        labs: _filterLabs(ref.watch(diagnosticCentresProvider).valueOrNull ?? const []),
                        doctorsLoading: ref.watch(doctorsProvider).isLoading,
                        clinicsLoading: ref.watch(clinicsProvider).isLoading,
                        labsLoading: ref.watch(diagnosticCentresProvider).isLoading,
                        showHospitalsLabs: _committedQuery.trim().length >= 2,
                        query: _committedQuery.trim().isNotEmpty ? _committedQuery.trim() : (_departmentFilterTitle ?? ''),
                        departmentTitle: _departmentFilterTitle,
                        onClearDepartment: () => setState(() {
                          _departmentFilterId = null;
                          _departmentFilterTitle = null;
                        }),
                        sortKey: showNearestSort ? null : _sortKey,
                        onSort: (v) => setState(() {
                          _sortKey = v;
                          _sortChosen = true;
                        }),
                        popular: extras,
                        recent: recent,
                        onOpenDoctor: (d) => context.push('/doctor/${doctorRouteSegment(d)}'),
                        onOpenClinic: (c) {
                          final title = hospitalBranchDisplayTitle(c);
                          context.push(
                            '/hospital/${Uri.encodeComponent(title)}/${clinicRouteSegment(c)}${_carryQuery()}',
                          );
                        },
                        onOpenLab: (c) => context.push(
                          '/diagnostics/centres/${diagnosticCentreRouteSegment(c)}${_carryQuery()}',
                        ),
                        onRefresh: () async {
                          ref.invalidate(doctorsProvider);
                          ref.invalidate(clinicsProvider);
                          ref.invalidate(diagnosticCentresProvider);
                        },
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, 24),
                        children: [...extras, ...recent],
                      ),
          ),
        ],
      ),
    );
  }

  IconData _iconForType(String? type) {
    return switch (type) {
      'doctor' => Icons.person_outline,
      'department' || 'specialization' => Icons.medical_services_outlined,
      'clinic' || 'hospital' => Icons.local_hospital_outlined,
      'diagnostic_centre' || 'lab' || 'test' || 'package' => Icons.science_outlined,
      _ => Icons.search_rounded,
    };
  }
}

final class _ResultsBody extends StatefulWidget {
  const _ResultsBody({
    super.key,
    required this.doctors,
    required this.clinics,
    required this.labs,
    required this.doctorsLoading,
    required this.clinicsLoading,
    required this.labsLoading,
    required this.showHospitalsLabs,
    this.doctorFallback,
    this.clinicFallback,
    this.doctorsFallbackLoading = false,
    this.clinicsFallbackLoading = false,
    required this.onOpenDoctor,
    required this.onOpenClinic,
    required this.onOpenLab,
    required this.onRefresh,
    this.query = '',
    required this.onClearDepartment,
    required this.sortKey,
    required this.onSort,
    required this.popular,
    required this.recent,
    this.departmentTitle,
  });

  final List<Map<String, dynamic>> doctors;
  final List<Map<String, dynamic>> clinics;
  final List<Map<String, dynamic>> labs;
  final bool doctorsLoading;
  final bool clinicsLoading;
  final bool labsLoading;
  final bool showHospitalsLabs;
  final NearbyFallback? doctorFallback;
  final NearbyFallback? clinicFallback;
  final bool doctorsFallbackLoading;
  final bool clinicsFallbackLoading;
  final String? departmentTitle;
  final VoidCallback onClearDepartment;

  /// Null while a nearby result is still in its nearest-first order.
  final String? sortKey;
  final ValueChanged<String> onSort;
  final List<Widget> popular;
  final List<Widget> recent;
  final ValueChanged<Map<String, dynamic>> onOpenDoctor;
  final ValueChanged<Map<String, dynamic>> onOpenClinic;
  final ValueChanged<Map<String, dynamic>> onOpenLab;
  final Future<void> Function() onRefresh;

  /// What was searched (or the department picked): hospitals with doctors for it are listed first.
  final String query;

  @override
  State<_ResultsBody> createState() => _ResultsBodyState();
}

final class _ResultsBodyState extends State<_ResultsBody> {
  bool _allDoctors = false;
  bool _allClinics = false;
  bool _allLabs = false;
  bool _allHospitalsFor = false;

  Widget _more(int total, String kind, VoidCallback show) => Align(
        alignment: Alignment.centerLeft,
        child: TextButton(onPressed: show, child: Text('See all $total $kind', style: const TextStyle(fontWeight: FontWeight.w700))),
      );

  Widget get _progress => const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: LinearProgressIndicator(minHeight: 2));

  @override
  Widget build(BuildContext context) {
    final w = widget;
    if (w.doctorsLoading && w.doctors.isEmpty) {
      return const ListShimmerLoader();
    }
    final doctorCap = _allDoctors ? 40 : 3;
    final clinicCap = _allClinics ? 20 : 2;
    final labCap = _allLabs ? 20 : 2;
    final doctorNotice = w.doctorFallback != null && w.doctors.isNotEmpty ? w.doctorFallback!.notice('doctors') : '';
    final clinicNotice = w.clinicFallback != null && w.clinics.isNotEmpty ? w.clinicFallback!.notice('hospitals') : '';
    final searching = (w.doctors.isEmpty && w.doctorsFallbackLoading) || (w.clinics.isEmpty && (w.clinicsLoading || w.clinicsFallbackLoading));
    final nothing = !searching && w.doctors.isEmpty && (!w.showHospitalsLabs || (w.clinics.isEmpty && w.labs.isEmpty && !w.labsLoading));

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: w.onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 5, AppSpacing.screen, 24),
        children: [
          if (w.departmentTitle != null)
            Align(
              alignment: Alignment.centerLeft,
              child: InputChip(label: Text(w.departmentTitle!), onDeleted: w.onClearDepartment),
            ),
          if (doctorNotice.isNotEmpty) SearchNotice(doctorNotice),
          ...() {
            final label = w.query.trim().isNotEmpty ? w.query.trim() : (w.departmentTitle ?? '');
            final hospitals = label.length >= 2 && w.doctors.length >= 2 ? hospitalGroupsForDoctors(w.doctors) : const <HospitalGroup>[];
            if (hospitals.isEmpty) return const <Widget>[];
            final cap = _allHospitalsFor ? 12 : 3;
            return [
              DsLabel('Hospitals for “$label”', top: 6),
              DsGroup(children: [
                for (final (i, h) in hospitals.take(cap).indexed)
                  SearchPlaceRow.custom(
                    title: '${h.clinic['title']}',
                    subtitle: ['${h.doctors} doctor${h.doctors == 1 ? '' : 's'}', if (h.fromFee != null) 'from ₹${h.fromFee!.round()}', h.place].where((e) => e.isNotEmpty).join(' · '),
                    green: i.isOdd,
                    onTap: () => w.onOpenClinic(h.clinic),
                  ),
              ]),
              if (hospitals.length > cap && !_allHospitalsFor) _more(hospitals.length, 'hospitals', () => setState(() => _allHospitalsFor = true)),
              const SizedBox(height: 4),
            ];
          }(),
          if (w.doctors.length > 1)
            SearchSortLine(count: w.doctors.length, sortKey: w.sortKey, onSort: w.onSort),
          if (searching) _progress,
          for (final d in w.doctors.take(doctorCap))
            SearchDoctorRow(
              doctor: d,
              distance: w.doctorFallback?.distanceLabel(d),
              onTap: () => w.onOpenDoctor(d),
              trailing: CompareButton(doctor: d),
            ),
          if (w.doctors.length > doctorCap && !_allDoctors) _more(w.doctors.length, 'doctors', () => setState(() => _allDoctors = true)),
          if (nothing)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: DsMessage(art: 'art_med', title: 'Nothing matched', message: 'Try a doctor, speciality, hospital, area or test.'),
            ),
          ...w.popular,
          if (w.showHospitalsLabs && w.clinics.isNotEmpty) ...[
            const DsLabel('Hospitals', top: 17),
            if (clinicNotice.isNotEmpty) SearchNotice(clinicNotice),
            DsGroup(children: [
              for (final (i, c) in w.clinics.take(clinicCap).indexed)
                SearchPlaceRow.hospital(c, green: i.isOdd, distance: w.clinicFallback?.distanceLabel(c), onTap: () => w.onOpenClinic(c)),
            ]),
            if (w.clinics.length > clinicCap && !_allClinics) _more(w.clinics.length, 'hospitals', () => setState(() => _allClinics = true)),
          ],
          if (w.showHospitalsLabs && (w.labs.isNotEmpty || w.labsLoading)) ...[
            const DsLabel('Labs', top: 17),
            if (w.labs.isEmpty)
              _progress
            else
              DsGroup(children: [
                for (final (i, c) in w.labs.take(labCap).indexed) SearchPlaceRow.lab(c, green: i.isOdd, onTap: () => w.onOpenLab(c)),
              ]),
            if (w.labs.length > labCap && !_allLabs) _more(w.labs.length, 'labs', () => setState(() => _allLabs = true)),
          ],
          ...w.recent,
        ],
      ),
    );
  }
}
