import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/account/presentation/account_screens.dart' show faqListProvider;
import 'package:medislashapk/shared/utils/entity_filter.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/shared/widgets/page_parts.dart';

/// Questions from the website, one open at a time, with search.
final class FaqScreen extends ConsumerStatefulWidget {
  const FaqScreen({super.key});

  @override
  ConsumerState<FaqScreen> createState() => _FaqScreenState();
}

final class _FaqScreenState extends ConsumerState<FaqScreen> {
  final _search = TextEditingController();
  bool _searching = false;
  String _query = '';

  /// Question that is open; the first one until the reader chooses.
  String? _open;
  bool _chosen = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _toggleSearch() => setState(() {
        _searching = !_searching;
        if (!_searching) {
          _search.clear();
          _query = '';
        }
      });

  Future<void> _refresh() async {
    ref.invalidate(faqListProvider);
    try {
      await ref.read(faqListProvider.future);
    } catch (_) {
      // The error view shows it.
    }
  }

  @override
  Widget build(BuildContext context) {
    final faq = ref.watch(faqListProvider);
    return PageShell(
      title: 'FAQ',
      actions: [
        IconButton(
          tooltip: _searching ? 'Close search' : 'Search questions',
          onPressed: _toggleSearch,
          icon: Icon(_searching ? Icons.close_rounded : Icons.search_rounded, size: 22, color: AppColors.primary),
        ),
      ],
      body: faq.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(message: e.toString(), onRetry: () => ref.invalidate(faqListProvider)),
        data: (items) {
          if (items.isEmpty) return const EmptyStateView(title: 'No FAQ entries');
          final shown = filterEntities(items, _query, keys: const ['question', 'answer']);
          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 8, AppSpacing.screen, 28),
              children: [
                if (_searching)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Semantics(
                      label: 'Search FAQ',
                      child: TextField(
                        controller: _search,
                        autofocus: true,
                        onChanged: (v) => setState(() => _query = v),
                        decoration: softInput(hint: 'Search FAQ', icon: Icons.search_rounded),
                      ),
                    ),
                  )
                else
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: DsPromo(title: 'Quick answers', subtitle: 'The questions people ask most', art: 'art_brain'),
                  ),
                if (shown.isEmpty)
                  const EmptyStateView(title: 'No matches', subtitle: 'Try a different search term.', icon: Icons.search_off_rounded),
                for (final (i, item) in shown.indexed)
                  _Question(
                    question: item['question']?.toString() ?? '',
                    answer: item['answer']?.toString() ?? '',
                    open: _chosen ? _open == '${item['id'] ?? item['question']}' : i == 0 && _query.isEmpty,
                    onToggle: (open) => setState(() {
                      _chosen = true;
                      _open = open ? '${item['id'] ?? item['question']}' : null;
                    }),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

final class _Question extends StatelessWidget {
  const _Question({required this.question, required this.answer, required this.open, required this.onToggle});

  final String question;
  final String answer;
  final bool open;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(16);
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Semantics(
        button: true,
        expanded: open,
        child: Material(
          color: AppColors.surface,
          shape: RoundedRectangleBorder(borderRadius: shape, side: BorderSide(color: AppColors.border)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onToggle(!open),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(15, 24, 14, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: Text(question, style: TextStyle(color: AppColors.textPrimary, fontSize: 12.5, height: 1.45, fontWeight: FontWeight.w700))),
                      const SizedBox(width: 10),
                      Icon(open ? Icons.close_rounded : Icons.add_rounded, size: 18, color: AppColors.primary),
                    ],
                  ),
                  if (open)
                    Padding(
                      padding: const EdgeInsets.only(top: 17),
                      child: Text(answer, style: TextStyle(color: AppColors.textMuted, fontSize: 12, height: 1.42)),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
