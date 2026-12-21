import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:medislashapk/core/files/file_picker_service.dart';
import 'package:medislashapk/core/files/patient_upload.dart';
import 'package:medislashapk/features/book/presentation/question_files.dart';
import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/account/presentation/account_parity_screens.dart' show activeDepartmentsProvider, platformQuestionsProvider, platformQuestionThreadProvider;
import 'package:medislashapk/features/account/presentation/account_screens.dart' show doctorQuestionsProvider, doctorQuestionThreadProvider;
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';

String _day(dynamic raw) {
  final d = DateTime.tryParse(raw?.toString() ?? '');
  return d == null ? '' : DateFormat('d MMM').format(d);
}

bool _answered(Map<String, dynamic> q) {
  final status = q['status']?.toString().toLowerCase() ?? '';
  final replies = int.tryParse('${q['reply_count'] ?? q['replies_count'] ?? 0}') ?? 0;
  return status.contains('answer') || replies > 0 || (q['answer']?.toString().trim().isNotEmpty ?? false);
}

Widget _signIn(BuildContext context, String title) => DsScreen(
      title: title,
      bottom: DsButton('Log in', onPressed: () => context.push(RoutePaths.login)),
      body: const Center(child: DsMessage(icon: Icons.lock_outline_rounded, title: 'Log in to continue', message: 'Your questions and replies are saved to your account.')),
    );

/// Send a question to a department.
final class AskQuestionScreen extends ConsumerStatefulWidget {
  const AskQuestionScreen({super.key});

  @override
  ConsumerState<AskQuestionScreen> createState() => _AskQuestionScreenState();
}

final class _AskQuestionScreenState extends ConsumerState<AskQuestionScreen> {
  final _question = TextEditingController();
  String? _department;
  bool _loading = false;
  List<PickedUploadFile> _files = const [];

  @override
  void dispose() {
    _question.dispose();
    super.dispose();
  }

  void _say(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _pickDepartment(List<Map<String, dynamic>> items) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.listBackground,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.7,
        child: ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, 24), children: [
          DsGroup(children: [
            for (final d in items)
              if ((d['title'] ?? d['name']) case final name?) DsRow(title: '$name', selected: _department == '$name', onTap: () => Navigator.pop(ctx, '$name')),
          ]),
        ]),
      ),
    );
    if (picked != null && mounted) setState(() => _department = picked);
  }

  Future<void> _submit() async {
    final q = _question.text.trim();
    if (_department == null) return _say('Choose a department');
    if (q.length < 5) return _say('Describe your question in a few sentences');
    setState(() => _loading = true);
    try {
      final res = await ref.read(apiClientProvider).post(ApiEndpoints.addPlatformQuestion, auth: true, data: {'question': q, 'category': _department});
      if (!res.isSuccessful) throw ApiException(res.message ?? 'Could not submit');
      var unsent = 0;
      for (final file in _files) {
        try {
          await ref.read(patientUploadProvider)('patient/questions/platform/${res.createdId}/files', file, const {});
        } catch (_) {
          unsent++;
        }
      }
      ref.invalidate(platformQuestionsProvider);
      _question.clear();
      if (mounted) {
        setState(() => _files = const []);
        _say(unsent == 0 ? 'Question sent' : 'Question sent, but a file did not upload. Add it from the question.');
        context.push(RoutePaths.myDoctorQuestions);
      }
    } catch (e) {
      if (mounted) _say(e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(authStateProvider).isLoggedIn) return _signIn(context, 'Ask a specialist');
    final departments = ref.watch(activeDepartmentsProvider);
    return DsScreen(
      title: 'Ask a specialist',
      actions: [TextButton(onPressed: () => context.push(RoutePaths.myDoctorQuestions), child: const Text('My questions'))],
      bottom: DsButton('Send question', loading: _loading, onPressed: _submit),
      children: [
        const DsLabel('Department', top: 4),
        DsGroup(children: [
          DsRow(
            icon: Icons.medical_services_outlined,
            title: _department ?? (departments.isLoading ? 'Loading departments…' : 'Choose a department'),
            onTap: departments.hasValue ? () => _pickDepartment(departments.requireValue) : (departments.hasError ? () => ref.invalidate(activeDepartmentsProvider) : null),
          ),
        ]),
        const DsLabel('Your question'),
        TextField(controller: _question, minLines: 5, maxLines: 10, textCapitalization: TextCapitalization.sentences, decoration: dsInput(hint: 'Describe your symptoms and how long you have had them')),
        const DsLabel('Attach'),
        AttachmentPicker(files: _files, onChanged: (v) => setState(() => _files = v)),
        const DsFootnote('Not for emergencies. Call an ambulance if it is urgent.'),
      ],
    );
  }
}

/// Questions to doctors and to specialists, in one place.
final class MyQuestionsScreen extends ConsumerWidget {
  const MyQuestionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(authStateProvider).isLoggedIn) return _signIn(context, 'My questions');
    final doctor = ref.watch(doctorQuestionsProvider);
    final platform = ref.watch(platformQuestionsProvider);
    Future<void> reload() async {
      ref.invalidate(doctorQuestionsProvider);
      ref.invalidate(platformQuestionsProvider);
    }

    // Headings only when both kinds are listed.
    final both = (doctor.valueOrNull?.isNotEmpty ?? false) && (platform.valueOrNull?.isNotEmpty ?? false);

    Widget list(AsyncValue<List<Map<String, dynamic>>> async, String label, String Function(Map<String, dynamic>) subtitle, String route) => async.when(
          loading: () => const Padding(padding: EdgeInsets.all(20), child: LinearProgressIndicator()),
          error: (e, _) => ErrorStateView(message: e.toString(), onRetry: reload),
          data: (items) => items.isEmpty
              ? const SizedBox.shrink()
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (both) DsLabel(label) else const SizedBox(height: 11),
                  DsGroup(children: [
                    for (final q in items)
                      DsRow(
                        title: q['question']?.toString() ?? 'Question',
                        subtitle: subtitle(q),
                        trailing: _answered(q) ? const DsTag('Answered') : const DsTag('Waiting', tone: DsTone.warn),
                        onTap: () => context.push('$route/${q['id']}'),
                      ),
                  ]),
                ]),
        );

    final none = (doctor.valueOrNull?.isEmpty ?? false) && (platform.valueOrNull?.isEmpty ?? false);
    return DsScreen(
      title: 'My questions',
      onRefresh: reload,
      bottom: DsButton('Ask a new question', onPressed: () => context.push(RoutePaths.askSpecialist)),
      children: [
        const DsPromo(title: 'Ask without worry', subtitle: 'A specialist replies to you', art: 'art_ear'),
        list(platform, 'To specialists', (q) => [q['category']?.toString() ?? '', _day(q['created_at'])].where((e) => e.isNotEmpty).join(' · '), RoutePaths.askSpecialist),
        list(
          doctor,
          'To doctors',
          (q) => [q['doctor_name']?.toString() ?? '${q['doct_f_name'] ?? ''} ${q['doct_l_name'] ?? ''}'.trim(), _day(q['created_at'])].where((e) => e.isNotEmpty).join(' · '),
          RoutePaths.myDoctorQuestions,
        ),
        if (none) const DsFootnote('You have not asked a question yet.'),
        const DsLabel('How it works'),
        const DsChecklist(['Choose a department', 'Describe the problem and attach a report', 'A specialist replies here']),
        const DsFootnote('Not for emergencies.'),
      ],
    );
  }
}

/// One conversation. [specialist] picks the platform thread, otherwise a doctor thread.
final class QuestionThreadScreen extends ConsumerStatefulWidget {
  const QuestionThreadScreen({super.key, required this.threadId, required this.specialist});

  final String threadId;
  final bool specialist;

  @override
  ConsumerState<QuestionThreadScreen> createState() => _QuestionThreadScreenState();
}

final class _QuestionThreadScreenState extends ConsumerState<QuestionThreadScreen> {
  final _reply = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  void _reload() => widget.specialist ? ref.invalidate(platformQuestionThreadProvider(widget.threadId)) : ref.invalidate(doctorQuestionThreadProvider(widget.threadId));

  Future<void> _attach() async {
    try {
      final file = await pickPatientFile(context);
      if (file == null) return;
      await ref.read(patientUploadProvider)('patient/questions/${widget.specialist ? 'platform' : 'doctor'}/${widget.threadId}/files', file, const {});
      _reload();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _send() async {
    final body = _reply.text.trim();
    if (body.isEmpty) return;
    setState(() => _sending = true);
    try {
      await ref.read(apiClientProvider).post(
            widget.specialist ? ApiEndpoints.addPlatformQuestionReply : ApiEndpoints.addDoctorQuestionReply,
            auth: true,
            data: {widget.specialist ? 'platform_question_id' : 'doctor_question_id': widget.threadId, 'body': body},
          );
      _reply.clear();
      _reload();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final thread = widget.specialist ? ref.watch(platformQuestionThreadProvider(widget.threadId)) : ref.watch(doctorQuestionThreadProvider(widget.threadId));
    final me = '${ref.watch(authStateProvider).user?.id ?? ''}';

    List<Map<String, dynamic>> flatten(dynamic raw) => raw is List
        ? [
            for (final r in raw.whereType<Map>()) ...[Map<String, dynamic>.from(r), ...flatten(r['replies'])],
          ]
        : const [];

    return thread.when(
      loading: () => const DsScreen(title: 'Question', body: LoadingView()),
      error: (e, _) => DsScreen(title: 'Question', body: ErrorStateView(message: e.toString(), onRetry: _reload)),
      data: (data) {
        var replies = flatten(data['replies']);
        if (replies.isEmpty) replies = flatten(data['messages']);
        final answer = data['answer']?.toString().trim() ?? '';
        if (replies.isEmpty && answer.isNotEmpty) replies = [{'body': answer}];
        return DsScreen(
          title: 'Question',
          onRefresh: () async => _reload(),
          bottom: Row(children: [
            Expanded(child: TextField(controller: _reply, minLines: 1, maxLines: 4, decoration: dsInput(hint: 'Write a reply'))),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: 'Send',
              onPressed: _sending ? null : _send,
              style: IconButton.styleFrom(backgroundColor: AppColors.action, foregroundColor: Colors.white, minimumSize: const Size(48, 48)),
              icon: const Icon(Icons.arrow_upward_rounded),
            ),
          ]),
          children: [
            _Bubble(text: data['question']?.toString() ?? '', mine: true),
            ThreadAttachments(data['attachments']),
            for (final r in replies)
              _Bubble(
                text: r['body']?.toString() ?? r['message']?.toString() ?? r['reply']?.toString() ?? '',
                mine: me.isNotEmpty && '${r['author_user_id'] ?? ''}' == me,
                author: r['author_name']?.toString().trim().isNotEmpty == true ? r['author_name'].toString().trim() : (widget.specialist ? 'Specialist reply' : 'Doctor reply'),
              ),
            if (replies.isEmpty) const DsFootnote('Waiting for a reply.'),
            const DsLabel('Next step'),
            DsGroup(children: [
              DsRow(icon: Icons.medical_services_outlined, title: 'Consult a doctor', subtitle: 'Find a specialist near you', onTap: () => context.go(RoutePaths.doctors)),
              DsRow(icon: Icons.description_outlined, tone: DsTone.green, title: 'Attach a report', onTap: _attach),
            ]),
          ],
        );
      },
    );
  }
}

final class _Bubble extends StatelessWidget {
  const _Bubble({required this.text, required this.mine, this.author});

  final String text;
  final bool mine;
  final String? author;

  @override
  Widget build(BuildContext context) => Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.76),
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(color: mine ? AppColors.action : AppColors.tone(0xFFEEF0F4), borderRadius: BorderRadius.circular(19)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (!mine && author != null) Text(author!, style: TextStyle(color: AppColors.textPrimary, fontSize: 14, height: 1.43, fontWeight: FontWeight.w700)),
            Text(text, style: TextStyle(color: mine ? Colors.white : AppColors.textPrimary, fontSize: 14, height: 1.43)),
          ]),
        ),
      );
}
