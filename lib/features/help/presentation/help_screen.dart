import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/shared/widgets/page_parts.dart';

/// "Help and legal": support, legal pages and the account actions.
final class HelpScreen extends ConsumerWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loggedIn = ref.watch(authStateProvider).isLoggedIn;
    void open(String path) => context.push(path);

    return PageShell(
      title: 'Help and legal',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 8, AppSpacing.screen, 28),
        children: [
          DsPromo(
            title: "We're here to help",
            subtitle: 'Talk to the MediSlash team',
            art: 'art_psy',
            actionLabel: 'Contact us',
            onAction: () => open(RoutePaths.contactUs),
          ),
          const DsLabel('Support'),
          DsGroup(children: [
            DsRow(title: 'Contact us', icon: Icons.call_outlined, onTap: () => open(RoutePaths.contactUs)),
            DsRow(title: 'FAQ', icon: Icons.help_outline_rounded, tone: DsTone.green, onTap: () => open(RoutePaths.faq)),
            DsRow(title: 'About us', icon: Icons.info_outline_rounded, onTap: () => open(RoutePaths.aboutUs)),
          ]),
          const DsLabel('Legal'),
          DsGroup(children: [
            DsRow(title: 'Privacy policy', icon: Icons.lock_outline_rounded, onTap: () => open(RoutePaths.privacyPolicy)),
            DsRow(title: 'Terms and conditions', icon: Icons.description_outlined, tone: DsTone.green, onTap: () => open(RoutePaths.terms)),
            DsRow(title: 'Payment policy', icon: Icons.credit_card_rounded, onTap: () => open(RoutePaths.paymentPolicy)),
            DsRow(title: 'All legal pages', icon: Icons.description_outlined, tone: DsTone.green, onTap: () => open(RoutePaths.legal)),
          ]),
          const DsLabel('Account'),
          DsGroup(children: [
            if (loggedIn) ...[
              DsRow(
                title: 'Log out',
                icon: Icons.logout_rounded,
                onTap: () async {
                  await ref.read(authStateProvider.notifier).logout();
                  if (context.mounted) context.go(RoutePaths.home);
                },
              ),
              InkWell(
                onTap: () => open(RoutePaths.deleteAccount),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 52),
                  child: Center(
                    child: Text('Delete account', style: TextStyle(color: AppColors.error, fontSize: 15, fontWeight: FontWeight.w600)),
                  ),
                ),
              ),
            ] else
              DsRow(
                title: 'Log in',
                icon: Icons.login_rounded,
                onTap: () => open('${RoutePaths.login}?redirect=${Uri.encodeComponent(RoutePaths.help)}'),
              ),
          ]),
        ],
      ),
    );
  }
}
