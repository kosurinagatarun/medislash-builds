import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/account/presentation/account_ui.dart';
import 'package:medislashapk/features/account/presentation/documents_screens.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';

/// Website `/health-records`: appointments, prescriptions, vitals, files and
/// lab reports in one timeline (`patients/{id}/health-timeline`).
final healthTimelineProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final user = ref.watch(authStateProvider).user;
  if (user == null) return const [];
  final res = await ref.read(apiClientProvider).get(ApiEndpoints.healthTimeline('${user.id}'), auth: true);
  return res.listData;
});

String _iconForType(String type) => switch (type) {
      'appointment' => AcIcons.clock,
      'prescription' => AcIcons.pill,
      'vital' => AcIcons.pulse,
      'diagnostic_report' => AcIcons.flask,
      _ => AcIcons.file,
    };

/// Stored path of an attached document (prescription PDF, uploaded file, lab report).
String? _filePath(Map<String, dynamic> item) {
  final meta = item['meta'];
  if (meta is! Map) return null;
  for (final key in const ['pdf_file', 'file', 'file_path']) {
    final value = acText(meta[key]);
    if (value.isNotEmpty) return value;
  }
  return null;
}

String _fileUrl(String path) {
  if (path.startsWith('http')) return path;
  final clean = path.startsWith('/') ? path.substring(1) : path;
  return 'https://api.medislash.in/storage/$clean';
}

String _title(Map<String, dynamic> item) {
  final title = acText(item['title']);
  if (acText(item['type']) == 'appointment' && title.isNotEmpty && title != 'Appointment') return acDoctorName(title);
  return title.isEmpty ? 'Record' : title;
}

/// Second line of a row. [dated] puts the date in front, for the older months.
String _line(Map<String, dynamic> item, {required bool dated}) {
  final type = acText(item['type']);
  final date = acText(item['occurred_at']).isEmpty ? '' : acShortDate(item['occurred_at']);
  final subtitle = acText(item['subtitle']);
  final parts = switch (type) {
    'appointment' => dated ? [date, 'Appointment'] : ['Appointment', date],
    'prescription' => [date],
    _ => [if (dated) date, subtitle],
  };
  return parts.where((s) => s.isNotEmpty).join(' · ');
}

final class HealthRecordsScreen extends ConsumerWidget {
  const HealthRecordsScreen({super.key});

  void _tap(BuildContext context, Map<String, dynamic> item) {
    final type = acText(item['type']);
    final id = acText(item['id']);
    final path = _filePath(item);
    if (type == 'appointment' && id.isNotEmpty) {
      context.push('/appointment/$id');
    } else if (type == 'prescription' && id.isNotEmpty) {
      context.push(RoutePaths.prescriptionViewPath(id));
    } else if (type == 'vital') {
      context.push(RoutePaths.vitals);
    } else if (path != null) {
      acDocumentSheet(context, title: _title(item), url: _fileUrl(path));
    }
  }

  bool _tappable(Map<String, dynamic> item) =>
      const ['appointment', 'prescription', 'vital'].contains(acText(item['type'])) || _filePath(item) != null;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).user;
    if (user == null) return const AcLoginRequired(title: 'Health records', redirect: RoutePaths.healthRecords);

    final timeline = ref.watch(healthTimelineProvider);
    final first = acText(user.fName);
    final heading = first.isEmpty || first == 'Medislash' ? 'Your health story' : '$first\'s health story';

    return timeline.when(
      loading: () => const AcScreen(title: 'Health records', body: LoadingView()),
      error: (e, _) => AcScreen(title: 'Health records', body: ErrorStateView(message: e.toString(), onRetry: () => ref.invalidate(healthTimelineProvider))),
      data: (items) {
        // Newest month as the open timeline, earlier months grouped.
        final months = <String, List<Map<String, dynamic>>>{};
        for (final item in items) {
          final d = acDate(item['occurred_at']);
          months.putIfAbsent(d == null ? '' : DateFormat('yyyy-MM').format(d), () => []).add(item);
        }
        final groups = months.entries.toList();
        return AcScreen(
          title: 'Health records',
          onRefresh: () async => ref.invalidate(healthTimelineProvider),
          children: [
            DsPromo(
              title: heading,
              subtitle: items.isEmpty ? 'No records yet' : '${items.length} ${items.length == 1 ? 'record' : 'records'}, newest first',
              art: 'art_med',
              actionLabel: 'All files',
              onAction: () => context.push(RoutePaths.files),
            ),
            if (items.isEmpty) ...[
              const SizedBox(height: 14),
              const DsChecklist([
                'Appointments, prescriptions, vitals, files and lab reports appear here',
              ]),
            ] else ...[
              const SizedBox(height: 4),
              for (final (i, item) in groups.first.value.indexed)
                DsListRow(
                  leading: _TimelineTile(child: acListTile(_iconForType(acText(item['type'])), i)),
                  title: _title(item),
                  subtitle: _line(item, dated: false),
                  trailing: _tappable(item) ? acArrow() : const SizedBox.shrink(),
                  onTap: _tappable(item) ? () => _tap(context, item) : null,
                ),
              for (final group in groups.skip(1)) ...[
                DsLabel(_monthLabel(group.key)),
                DsGroup(children: [
                  for (final (i, item) in group.value.indexed)
                    acRow(
                      _iconForType(acText(item['type'])),
                      i,
                      _title(item),
                      subtitle: _line(item, dated: true),
                      onTap: _tappable(item) ? () => _tap(context, item) : null,
                    ),
                ]),
              ],
            ],
            const SizedBox(height: 12),
            DsGroup(children: [
              acRow(AcIcons.pill, 0, 'Prescriptions', onTap: () => context.push(RoutePaths.prescriptions)),
              acRow(AcIcons.pulse, 1, 'Vitals', onTap: () => context.push(RoutePaths.vitals)),
            ]),
          ],
        );
      },
    );
  }

  String _monthLabel(String key) {
    final d = DateTime.tryParse('$key-01');
    if (d == null) return 'Undated';
    return DateFormat(d.year == DateTime.now().year ? 'MMMM' : 'MMMM y').format(d);
  }
}

/// Tile with the line that runs down to the next record.
final class _TimelineTile extends StatelessWidget {
  const _TimelineTile({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 46,
        height: 46,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned(left: 22, top: 46, width: 2, height: 26, child: ColoredBox(color: AppColors.tone(0xFFD5E8F5))),
          child,
        ]),
      );
}
