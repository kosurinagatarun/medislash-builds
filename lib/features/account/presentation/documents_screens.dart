import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/api/document_links.dart';
import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/account/presentation/account_screens.dart';
import 'package:medislashapk/features/account/presentation/account_ui.dart';
import 'package:medislashapk/features/book/presentation/appointment_screens.dart' show appointmentDetailProvider;
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';

/// Prescriptions with their medicines, for the prescription page.
final prescriptionDetailsProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final user = ref.watch(authStateProvider).user;
  if (user == null) return const [];
  final res = await ref.read(apiClientProvider).get(
        ApiEndpoints.getPrescriptions,
        query: {'user_id': '${user.id}', 'show_prescription_item': '1'},
        auth: true,
      );
  return res.listData;
});

Future<void> _launch(BuildContext context, String url) async {
  final link = await browserDocumentUrl(ProviderScope.containerOf(context, listen: false).read(apiClientProvider), url);
  final uri = link == null ? null : Uri.tryParse(link);
  final opened = uri != null && await launchUrl(uri, mode: LaunchMode.externalApplication).catchError((_) => false);
  if (!opened && context.mounted) acToast(context, 'Could not open this file');
}

/// Open or share one stored document.
Future<void> acDocumentSheet(BuildContext context, {required String title, required String url}) => showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textPrimary, fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            DsGroup(children: [
              acRow(AcIcons.down, 0, 'Open', onTap: () {
                Navigator.pop(ctx);
                _launch(context, url);
              }),
              acRow(AcIcons.share, 1, 'Share', onTap: () {
                Navigator.pop(ctx);
                sharePdf(context, ProviderScope.containerOf(context, listen: false).read(apiClientProvider), url, fileName: title, text: title);
              }),
            ]),
          ]),
        ),
      ),
    );

/// Waits for typing to stop before searching.
mixin _DebouncedSearch<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  final search = TextEditingController();
  String query = '';
  Timer? _debounce;

  void onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) setState(() => query = value.trim());
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    search.dispose();
    super.dispose();
  }
}

String _fileName(Map<String, dynamic> file) => acText(file['file_name']).isEmpty ? 'File' : acText(file['file_name']);

final class FilesScreen extends ConsumerStatefulWidget {
  const FilesScreen({super.key});

  @override
  ConsumerState<FilesScreen> createState() => _FilesScreenState();
}

final class _FilesScreenState extends ConsumerState<FilesScreen> with _DebouncedSearch<FilesScreen> {
  Future<void> _removeFile(Map<String, dynamic> file) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove this file?'),
        content: Text(_fileName(file)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
        ],
      ),
    );
    if (yes != true) return;
    try {
      final res = await ref.read(apiClientProvider).post('patient/files/${file['id']}/delete', auth: true);
      if (!res.isSuccessful) throw ApiException(res.message ?? 'Could not remove the file');
      ref.invalidate(filesProvider);
    } catch (e) {
      if (mounted) acToast(context, e.toString());
    }
  }

  /// Counts by what the stored file really is.
  List<(String, String)> _storage(List<Map<String, dynamic>> files) {
    var pdf = 0, images = 0;
    for (final f in files) {
      final path = acText(f['file']).split('?').first.toLowerCase();
      if (path.endsWith('.pdf')) pdf++;
      if (const ['.jpg', '.jpeg', '.png', '.webp'].any(path.endsWith)) images++;
    }
    return [('${files.length}', files.length == 1 ? 'file' : 'files'), ('$pdf', 'PDF'), ('$images', images == 1 ? 'image' : 'images')];
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(authStateProvider).isLoggedIn) return const AcLoginRequired(title: 'Files', redirect: RoutePaths.files);
    final files = ref.watch(filesProvider(query));
    final me = '${ref.watch(authStateProvider).user?.id ?? ''}';
    return AcScreen(
      title: 'Files',
      bottom: DsButton('Upload file', onPressed: () => context.push(RoutePaths.uploadFile)),
      onRefresh: () async => ref.invalidate(filesProvider),
      children: [
        const DsPromo(title: 'Reports in one place', subtitle: 'Share them with any doctor', art: 'art_xray'),
        const SizedBox(height: 12),
        AcSearchField(hint: 'Search files', controller: search, onChanged: onSearch),
        const SizedBox(height: 4),
        ...files.when(
          loading: () => const [SizedBox(height: 220, child: LoadingView())],
          error: (e, _) => [SizedBox(height: 360, child: ErrorStateView(message: e.toString(), onRetry: () => ref.invalidate(filesProvider)))],
          data: (items) {
            if (items.isEmpty) {
              return [
                DsMessage(
                  title: query.isEmpty ? 'No files yet' : 'No file matches your search',
                  message: query.isEmpty ? 'You will be able to access them once the doctor uploads the necessary documents.' : null,
                  icon: Icons.folder_open_rounded,
                ),
              ];
            }
            return [
              for (final (i, file) in items.indexed)
                DsListRow(
                  leading: acListTile(AcIcons.file, i + 1),
                  title: _fileName(file),
                  subtitle: [acShortDate(file['created_at']), acText(file['f_name'])].where((s) => s.isNotEmpty).join(' · '),
                  onTap: () => acDocumentSheet(context, title: _fileName(file), url: patientFileUrl(file)),
                  trailing: me.isNotEmpty && '${file['uploaded_by_user_id'] ?? ''}' == me
                      ? IconButton(
                          padding: EdgeInsets.zero,
                          alignment: Alignment.centerRight,
                          tooltip: 'Remove ${_fileName(file)}',
                          onPressed: () => _removeFile(file),
                          icon: Icon(Icons.delete_outline_rounded, size: 20, color: AppColors.error),
                        )
                      : IconButton(
                          padding: EdgeInsets.zero,
                          alignment: Alignment.centerRight,
                          tooltip: 'Download ${_fileName(file)}',
                          onPressed: () => _launch(context, patientFileUrl(file)),
                          icon: AcIcon(AcIcons.down, size: 17, color: AppColors.disabled),
                        ),
                ),
              if (query.isEmpty) ...[
                const DsLabel('Storage'),
                DsStats(_storage(items)),
                const DsFootnote('Your uploads and files from your hospitals appear here. You can remove your own.'),
              ],
            ];
          },
        ),
      ],
    );
  }
}

String _doctor(Map<String, dynamic> item) {
  final name = '${acText(item['doctor_f_name'] ?? item['doctor_name'])} ${acText(item['doctor_l_name'])}'.trim();
  return name.isEmpty ? 'Prescription' : acDoctorName(name);
}

String _stored(Map<String, dynamic> item) {
  for (final key in const ['pdf_file', 'file', 'pdf', 'url']) {
    if (acText(item[key]).isNotEmpty) return acText(item[key]);
  }
  return '';
}

/// Address of the prescription document, or null when there is none.
String? prescriptionUrl(Map<String, dynamic> item) {
  final raw = _stored(item);
  if (raw.isNotEmpty) return raw.startsWith('http') ? raw : resolveMediaUrl(raw);
  final id = acText(item['id']);
  return id.isEmpty ? null : 'https://api.medislash.in/api/v1/prescription/generatePDF/$id';
}

Future<void> _download(BuildContext context, Map<String, dynamic> item) async {
  final url = prescriptionUrl(item);
  if (url == null) return acToast(context, 'No prescription file available');
  await _launch(context, url);
}

dynamic _issued(Map<String, dynamic> item) => acText(item['date']).isEmpty ? item['created_at'] : item['date'];

final class PrescriptionsScreen extends ConsumerStatefulWidget {
  const PrescriptionsScreen({super.key});

  @override
  ConsumerState<PrescriptionsScreen> createState() => _PrescriptionsScreenState();
}

final class _PrescriptionsScreenState extends ConsumerState<PrescriptionsScreen> with _DebouncedSearch<PrescriptionsScreen> {
  String _when(Map<String, dynamic> item) {
    final self = acText(ref.read(authStateProvider).user?.fName).toLowerCase();
    final patient = acText(item['patient_f_name']);
    return [
      acShortDate(_issued(item), pattern: 'd MMMM'),
      if (patient.toLowerCase() != self) patient,
    ].where((s) => s.isNotEmpty).join(' · ');
  }

  void _view(Map<String, dynamic> item) {
    final id = acText(item['id']);
    if (id.isEmpty) {
      _download(context, item);
    } else {
      context.push(RoutePaths.prescriptionViewPath(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(authStateProvider).isLoggedIn) return const AcLoginRequired(title: 'Prescriptions', redirect: RoutePaths.prescriptions);
    final rx = ref.watch(prescriptionsProvider(query));
    final searchable = query.isNotEmpty || (rx.valueOrNull?.length ?? 0) > 5;
    return AcScreen(
      title: 'Prescriptions',
      onRefresh: () async => ref.invalidate(prescriptionsProvider),
      children: [
        const DsPromo(title: 'Your prescriptions', subtitle: 'Saved after every consultation', art: 'art_blood'),
        if (searchable) ...[
          const SizedBox(height: 12),
          AcSearchField(key: const ValueKey('rx-search'), hint: 'Search prescriptions', controller: search, onChanged: onSearch),
        ],
        const SizedBox(height: 4),
        ...rx.when(
          loading: () => const [SizedBox(height: 220, child: LoadingView())],
          error: (e, _) => [SizedBox(height: 360, child: ErrorStateView(message: e.toString(), onRetry: () => ref.invalidate(prescriptionsProvider)))],
          data: (items) {
            if (items.isEmpty) {
              return [
                DsMessage(
                  title: query.isEmpty ? 'No prescriptions yet' : 'No prescription matches your search',
                  message: query.isEmpty ? 'You will be able to access them once the doctor uploads the necessary documents.' : null,
                  icon: Icons.medication_outlined,
                ),
              ];
            }
            return [
              for (final (i, item) in items.take(2).indexed)
                DsListRow(
                  leading: acListTile(AcIcons.pill, i),
                  title: _doctor(item),
                  subtitle: _when(item),
                  onTap: () => _view(item),
                  trailing: IconButton(
                    padding: EdgeInsets.zero,
                    alignment: Alignment.centerRight,
                    tooltip: 'Download prescription',
                    onPressed: () => _download(context, item),
                    icon: AcIcon(AcIcons.down, size: 17, color: AppColors.disabled),
                  ),
                ),
              if (items.length > 2) ...[
                const DsLabel('Earlier'),
                DsGroup(children: [
                  for (final (i, item) in items.skip(2).indexed) acRow(AcIcons.pill, i, _doctor(item), subtitle: _when(item), onTap: () => _view(item)),
                ]),
              ],
            ];
          },
        ),
        const SizedBox(height: 12),
        DsGroup(children: [
          acRow(AcIcons.file, 0, 'All medical files', subtitle: 'Reports and scans', onTap: () => context.push(RoutePaths.files)),
        ]),
      ],
    );
  }
}

/// One prescription: what the doctor wrote, the document and the visit.
final class PrescriptionViewScreen extends ConsumerWidget {
  const PrescriptionViewScreen({super.key, required this.prescriptionId});

  final String prescriptionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(authStateProvider).isLoggedIn) {
      return AcLoginRequired(title: 'Prescription', redirect: RoutePaths.prescriptionViewPath(prescriptionId));
    }
    final all = ref.watch(prescriptionDetailsProvider);
    return all.when(
      loading: () => const AcScreen(title: 'Prescription', body: LoadingView()),
      error: (e, _) => AcScreen(title: 'Prescription', body: ErrorStateView(message: e.toString(), onRetry: () => ref.invalidate(prescriptionDetailsProvider))),
      data: (items) {
        final found = items.where((p) => acText(p['id']) == prescriptionId);
        if (found.isEmpty) {
          return const AcScreen(title: 'Prescription', body: EmptyStateView(title: 'Prescription not found', icon: Icons.medication_outlined));
        }
        return _page(context, ref, found.first);
      },
    );
  }

  Widget _page(BuildContext context, WidgetRef ref, Map<String, dynamic> item) {
    final appointmentId = acText(item['appointment_id']);
    final visit = appointmentId.isEmpty ? null : ref.watch(appointmentDetailProvider(appointmentId)).valueOrNull;
    final doctor = _doctor(item);
    final date = acShortDate(_issued(item), pattern: 'd MMM y');
    String of(String key) => acText(visit?[key]);
    final hospital = ['organisation_name', 'hospital_name', 'clinic_title', 'clinic_name'].map(of).firstWhere((s) => s.isNotEmpty, orElse: () => '');
    final patient = '${acText(item['patient_f_name'])} ${acText(item['patient_l_name'])}'.trim();
    final doctorId = of('doct_id');

    return AcScreen(
      title: 'Prescription',
      children: [
        const SizedBox(height: 6),
        DsCard(
          radius: 20,
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: double.infinity,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(doctor, style: TextStyle(color: AppColors.textPrimary, fontSize: 15.5, fontWeight: FontWeight.w700)),
              if (date.isNotEmpty) Text(date, style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        _Paper(item: item),
        const SizedBox(height: 12),
        DsGroup(children: [
          acRow(AcIcons.down, 0, 'Download PDF', onTap: () => _download(context, item)),
          // Without a stored file the only address needs this account's login.
          if (_stored(item).isNotEmpty) acRow(AcIcons.share, 1, 'Share', onTap: () => sharePdf(context, ref.read(apiClientProvider), prescriptionUrl(item)!, fileName: 'MediSlash-prescription', text: 'Prescription from $doctor')),
        ]),
        const DsLabel('Visit'),
        DsSummary([
          ('Doctor', doctor),
          if (hospital.isNotEmpty) ('Hospital', hospital),
          if (patient.isNotEmpty) ('Patient', patient),
          if (of('date').isNotEmpty) ('Date', acShortDate(of('date'), pattern: 'd MMM y')) else if (date.isNotEmpty) ('Date', date),
        ]),
        if (doctorId.isNotEmpty) ...[
          const SizedBox(height: 12),
          DsGroup(children: [
            acRow(AcIcons.steth, 0, 'Consult again', subtitle: 'Same doctor', onTap: () => context.push('/doctor/$doctorId')),
          ]),
        ],
      ],
    );
  }
}

/// The written part of a prescription.
final class _Paper extends StatelessWidget {
  const _Paper({required this.item});

  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final medicines = (item['items'] is List ? item['items'] as List : const [])
        .whereType<Map>()
        .where((m) => acText(m['medicine_name']).isNotEmpty)
        .toList();
    final notes = [
      for (final (key, label) in const [('problem_desc', 'Problem'), ('test', 'Tests'), ('advice', 'Advice')])
        if (acText(item[key]).isNotEmpty) (label, acText(item[key])),
    ];
    Widget heading(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(text, style: TextStyle(color: AppColors.textMuted, fontSize: 12, fontWeight: FontWeight.w600)),
        );
    Widget body(String text, {bool strong = false}) =>
        Text(text, style: TextStyle(color: AppColors.textPrimary, fontSize: 13.5, height: 1.4, fontWeight: strong ? FontWeight.w600 : FontWeight.w400));

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 150),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.border), boxShadow: AppShadows.soft),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (medicines.isEmpty && notes.isEmpty) Padding(padding: const EdgeInsets.only(bottom: 10), child: body('Open the PDF to read this prescription.')),
        if (medicines.isNotEmpty) ...[
          heading('Medicines'),
          for (final m in medicines)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                body(acText(m['medicine_name']), strong: true),
                if (['dosage', 'time', 'duration', 'notes'].any((k) => acText(m[k]).isNotEmpty))
                  Text(
                    ['dosage', 'time', 'duration', 'notes'].map((k) => acText(m[k])).where((s) => s.isNotEmpty).join(' · '),
                    style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                  ),
              ]),
            ),
        ],
        for (final n in notes)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [heading(n.$1), body(n.$2)]),
          ),
      ]),
    );
  }
}
