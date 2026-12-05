import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:medislashapk/core/location/selected_city_provider.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/book/data/book_providers.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/shared/widgets/network_media_image.dart';

void _openDepartment(BuildContext context, Map<String, dynamic> d) => context.push('/department/${departmentRouteSegment(d)}');

Widget _art(Map<String, dynamic> d, {BoxFit fit = BoxFit.cover}) => NetworkMediaImage(
      url: entityImageUrl(d),
      fit: fit,
      placeholderIcon: Icons.medical_services_outlined,
      backgroundColor: AppColors.surfaceSubtle,
      memCacheWidth: 320,
    );

/// Short labels the approved design uses where the full name does not fit under a tile.
const _shortNames = <String, String>{
  'general physician': 'General',
  'cardiothoracic and vascular surgery': 'Heart surgery',
  'obstetrics and gynaecology': 'Obstetrics',
};

String departmentShortName(String title) => _shortNames[title.trim().toLowerCase()] ?? title;

/// Quiet filled search field used on the picture grids.
InputDecoration _filledSearch(String hint, {double vertical = 9}) {
  final none = OutlineInputBorder(borderRadius: BorderRadius.circular(17), borderSide: BorderSide.none);
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: AppColors.textMuted, fontSize: vertical > 10 ? 14 : 15),
    prefixIcon: Icon(Icons.search_rounded, size: 20, color: AppColors.textMuted),
    prefixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
    filled: true,
    fillColor: AppColors.surfaceSubtle,
    isDense: true,
    contentPadding: EdgeInsets.symmetric(vertical: vertical),
    border: none,
    enabledBorder: none,
    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(17), borderSide: BorderSide(color: AppColors.action, width: 1.5)),
  );
}

/// Cut-out art bundled with the design for the four main specialities.
const _cutouts = <String, String>{'general': 'art_gp', 'ortho': 'art_ortho', 'ent': 'art_ear', 'pulmonology': 'art_lungs'};

String? _cutout(String title) {
  final t = title.trim().toLowerCase();
  for (final e in _cutouts.entries) {
    if (e.key == 'ent' ? t == 'ent' : t.startsWith(e.key)) return 'assets/design/${e.value}.webp';
  }
  return null;
}

/// All departments as a three column picture grid.
final class DepartmentsScreen extends ConsumerStatefulWidget {
  const DepartmentsScreen({super.key});

  @override
  ConsumerState<DepartmentsScreen> createState() => _DepartmentsScreenState();
}

final class _DepartmentsScreenState extends ConsumerState<DepartmentsScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final departments = ref.watch(departmentsProvider);
    final all = departments.valueOrNull ?? const <Map<String, dynamic>>[];
    final q = _query.trim().toLowerCase();
    final shown = q.isEmpty ? all : all.where((d) => entityTitle(d).toLowerCase().contains(q)).toList();

    return DsScreen(
      title: 'Departments',
      actions: [TextButton(onPressed: () => context.push(RoutePaths.specialities), child: const Text('Symptoms'))],
      onRefresh: () async => ref.invalidate(departmentsProvider),
      body: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 7, AppSpacing.screen, 13),
            sliver: SliverToBoxAdapter(
              child: TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: _filledSearch(all.isEmpty ? 'Search departments' : 'Search ${all.length} departments'),
              ),
            ),
          ),
          if (departments.isLoading && all.isEmpty)
            const SliverToBoxAdapter(child: SizedBox(height: 300, child: LoadingView()))
          else if (departments.hasError && all.isEmpty)
            SliverToBoxAdapter(child: ErrorStateView(message: departments.error.toString(), onRetry: () => ref.invalidate(departmentsProvider)))
          else if (shown.isEmpty)
            const SliverToBoxAdapter(child: EmptyStateView(title: 'No departments found', icon: Icons.search_off_rounded))
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, 28),
              sliver: SliverLayoutBuilder(
                builder: (context, c) {
                  final width = (c.crossAxisExtent - 20) / 3;
                  return SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 3,
                      crossAxisSpacing: 10,
                      mainAxisExtent: width + 6 + 28 * MediaQuery.textScalerOf(context).scale(1),
                    ),
                    itemCount: shown.length,
                    itemBuilder: (context, i) => Semantics(
                      button: true,
                      label: entityTitle(shown[i]),
                      excludeSemantics: true,
                      onTap: () => _openDepartment(context, shown[i]),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => _openDepartment(context, shown[i]),
                        child: Column(children: [
                          ClipRRect(borderRadius: BorderRadius.circular(20), child: SizedBox(width: width, height: width, child: _art(shown[i]))),
                          const SizedBox(height: 6),
                          Text(departmentShortName(entityTitle(shown[i])), maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textPrimary, fontSize: 11.5, height: 1.25, fontWeight: FontWeight.w700)),
                        ]),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

const _problems = <(String label, List<String> departments)>[
  ('Knee pain', ['ortho']),
  ('Fever', ['general physician', 'general medicine']),
  ('Ear pain', ['ent']),
  ('Cough', ['pulmonology']),
  ('Sugar', ['diabet', 'endocrin']),
];

Map<String, dynamic>? _match(List<Map<String, dynamic>> departments, List<String> needles) {
  for (final n in needles) {
    for (final d in departments) {
      final title = entityTitle(d).toLowerCase();
      if (n == 'ent' ? title == 'ent' : title.startsWith(n)) return d;
    }
  }
  return null;
}

/// Pick by speciality or by problem.
final class SpecialitiesScreen extends ConsumerStatefulWidget {
  const SpecialitiesScreen({super.key});

  @override
  ConsumerState<SpecialitiesScreen> createState() => _SpecialitiesScreenState();
}

final class _SpecialitiesScreenState extends ConsumerState<SpecialitiesScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(departmentsProvider).valueOrNull ?? const <Map<String, dynamic>>[];
    final main = [
      for (final needles in const [['general physician', 'general medicine'], ['ortho'], ['ent'], ['pulmonology']])
        if (_match(all, needles) case final d?) d,
    ];
    final q = _query.trim().toLowerCase();
    final found = q.isEmpty
        ? const <Map<String, dynamic>>[]
        : {
            for (final p in _problems)
              if (p.$1.toLowerCase().contains(q)) if (_match(all, p.$2) case final d?) d,
            ...all.where((d) => entityTitle(d).toLowerCase().contains(q)),
          }.toList();
    final problems = [for (final p in _problems) if (_match(all, p.$2) case final d?) (p.$1, d)];

    return DsScreen(
      title: 'Specialities',
      padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 9, AppSpacing.screen, 28),
      children: [
        TextField(onChanged: (v) => setState(() => _query = v), decoration: _filledSearch('What is bothering you?', vertical: 15)),
        const SizedBox(height: 14),
        if (q.isNotEmpty)
          if (found.isEmpty)
            const EmptyStateView(title: 'No speciality found', icon: Icons.search_off_rounded)
          else
            DsGroup(children: [for (final d in found) DsRow(title: entityTitle(d), icon: Icons.medical_services_outlined, onTap: () => _openDepartment(context, d))])
        else ...[
          if (all.isEmpty) const SizedBox(height: 240, child: LoadingView()),
          LayoutBuilder(
            builder: (context, c) => Wrap(spacing: 10, runSpacing: 10, children: [
              for (final d in main)
                SizedBox(
                  width: (c.maxWidth - 10) / 2,
                  height: 132,
                  child: Material(
                    color: AppColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(22),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _openDepartment(context, d),
                      child: Stack(children: [
                        Positioned(
                          right: 8,
                          bottom: 8,
                          width: 92,
                          height: 88,
                          child: switch (_cutout(entityTitle(d))) {
                            final String asset => Image.asset(asset, fit: BoxFit.contain, excludeFromSemantics: true),
                            null => ClipRRect(borderRadius: BorderRadius.circular(18), child: _art(d)),
                          },
                        ),
                        Positioned(left: 11, top: 10, right: 40, child: Text(entityTitle(d), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textPrimary, fontSize: 14, height: 1.2, fontWeight: FontWeight.w800))),
                      ]),
                    ),
                  ),
                ),
            ]),
          ),
          if (problems.isNotEmpty) ...[
            Padding(padding: const EdgeInsets.fromLTRB(0, 20, 0, 10), child: Text('Or tell us the problem', style: TextStyle(color: AppColors.textPrimary, fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.25))),
            Wrap(spacing: 8, runSpacing: 8, children: [for (final p in problems) DsChoice(label: p.$1, selected: false, onTap: () => _openDepartment(context, p.$2))]),
          ],
        ],
      ],
    );
  }
}
