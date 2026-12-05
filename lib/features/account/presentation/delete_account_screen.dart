import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/features/account/presentation/account_ui.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/shared/widgets/page_parts.dart';

final class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

final class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  bool _loading = false;

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('This cannot be undone'),
        content: const Text(
          'Your profile, family members, readings and requests will be permanently deleted. '
          'Visit, prescription, lab and payment records are kept where the law requires.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep account')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Delete', style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _loading = true);
    try {
      final messenger = ScaffoldMessenger.of(context);
      final router = GoRouter.of(context);
      await ref.read(authStateProvider.notifier).deleteAccount();
      router.go(RoutePaths.home);
      messenger.showSnackBar(const SnackBar(content: Text('Account deleted')));
    } catch (e) {
      if (mounted) acToast(context, e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(authStateProvider).isLoggedIn && !_loading) {
      return const AcLoginRequired(title: 'Delete account', redirect: RoutePaths.deleteAccount);
    }
    return AcScreen(
      title: 'Delete account',
      bottom: DsButton('Delete my account', kind: DsButtonKind.danger, arrow: false, loading: _loading, onPressed: _delete),
      body: const StateBody(
        title: 'Delete your account?',
        message: 'Your profile, family members, readings and requests are removed. Visit, prescription, lab and '
            'payment records are kept where the law requires. Wallet money cannot be used afterwards.',
        icon: Icons.warning_amber_rounded,
      ),
    );
  }
}
