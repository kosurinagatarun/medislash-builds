import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/account/presentation/account_screens.dart';
import 'package:medislashapk/features/account/presentation/account_ui.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';

/// "₹250" or "₹250.50".
String formatRupees(num value) => '₹${NumberFormat(value == value.roundToDouble() ? '#,##0' : '#,##0.00', 'en_IN').format(value)}';

/// Wallet balance from the fresh profile, falling back to the stored session.
double walletBalanceOf(Map<String, dynamic>? profile, Map<String, dynamic>? session) =>
    double.tryParse('${profile?['wallet_amount'] ?? profile?['wallet'] ?? session?['wallet_amount'] ?? 0}') ?? 0;

typedef _Link = (String path, String title, String route);

final class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

final class _ProfileScreenState extends ConsumerState<ProfileScreen> {

  Future<void> _logout() async {
    await ref.read(authStateProvider.notifier).logout();
    if (mounted) context.go(RoutePaths.home);
  }

  Widget _links(List<_Link> links) => DsGroup(children: [
        for (final (i, l) in links.indexed) acRow(l.$1, i, l.$2, onTap: () => context.push(l.$3)),
      ]);

  List<Widget> _helpAndAccount({required bool loggedIn}) => [
        const DsLabel('App'),
        DsGroup(children: [
          if (loggedIn) acRow(AcIcons.bell, 0, 'Notifications', onTap: () => context.push(RoutePaths.notifications)),
          acRow(AcIcons.info, 1, 'Help and legal', onTap: () => context.push(RoutePaths.help)),
        ]),
        const DsLabel('Services'),
        _links(const [
          (AcIcons.help, 'Ask a specialist', RoutePaths.askSpecialist),
          (AcIcons.steth, 'Second opinion', RoutePaths.secondOpinion),
          (AcIcons.users, 'Home care', RoutePaths.homeCare),
          (AcIcons.alert, 'Ambulance', RoutePaths.ambulance),
        ]),
      ];

  Widget _appearance() => DsGroup(children: [
        acRow(AcIcons.moon, 0, 'Appearance', subtitle: 'Light or dark', onTap: () => context.push(RoutePaths.appearance)),
      ]);

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authStateProvider);
    if (!auth.isLoggedIn) {
      return AcScreen(
        title: 'Profile',
        showBack: !widget.embedded,
        children: [
          const DsMessage(title: 'Log in to your profile', message: 'Appointments, records and your wallet are in one place.', icon: Icons.person_outline_rounded),
          DsButton('Log in', onPressed: () => context.push(RoutePaths.login)),
          const SizedBox(height: 16),
          _appearance(),
          ..._helpAndAccount(loggedIn: false),
        ],
      );
    }

    final user = auth.user!;
    final profile = ref.watch(profileProvider);
    final data = <String, dynamic>{...user.raw, ...?profile.valueOrNull};
    final fullName = '${acText(data['f_name'])} ${acText(data['l_name'])}'.trim();
    final name = fullName.isEmpty ? user.displayName : fullName;
    final phone = acPhone(data['isd_code'] ?? user.isdCode, data['phone'] ?? user.phone);
    final image = acText(data['image']);

    return AcScreen(
      title: 'Profile',
      showBack: !widget.embedded,
      onRefresh: () async {
        ref.invalidate(profileProvider);
        await ref.read(profileProvider.future).catchError((_) => <String, dynamic>{});
      },
      children: [
        // See-through card: the wash shows behind it.
        Material(
          color: AppColors.surface.withValues(alpha: AppColors.dark ? 0.7 : 0.18),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: AppColors.textPrimary.withValues(alpha: 0.06))),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
          onTap: () => context.push(RoutePaths.editProfile),
          child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            AcAvatar(name: name, imageUrl: image.isEmpty ? null : resolveMediaUrl(image)),
            const SizedBox(width: 13),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textPrimary, fontSize: 15.5, fontWeight: FontWeight.w700, letterSpacing: -0.2)),
                if (phone.isNotEmpty) Text(phone, style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
              ]),
            ),
            const SizedBox(width: 8),
            Semantics(label: 'Edit profile', child: acChevron(AppColors.textPrimary)),
          ]),
          ),
          ),
        ),
        const SizedBox(height: 10),
        Semantics(
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => context.push(RoutePaths.wallet),
            child: DsGradientPanel(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Wallet balance', style: TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)),
                Text(formatRupees(walletBalanceOf(profile.valueOrNull, user.raw)), style: const TextStyle(color: Colors.white, fontSize: 30, height: 1.3, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 12),
        _appearance(),
        const DsLabel('Care'),
        _links(const [
          (AcIcons.calendar, 'Appointments', RoutePaths.appointments),
          (AcIcons.help, 'My questions', RoutePaths.myDoctorQuestions),
          (AcIcons.flask, 'Lab orders', RoutePaths.diagnosticOrders),
        ]),
        const DsLabel('Records'),
        _links(const [
          (AcIcons.file, 'Health records', RoutePaths.healthRecords),
          (AcIcons.pulse, 'Vitals', RoutePaths.vitals),
          (AcIcons.pill, 'Prescriptions', RoutePaths.prescriptions),
          (AcIcons.down, 'Files', RoutePaths.files),
          (AcIcons.users, 'Family members', RoutePaths.familyMembers),
        ]),
        ..._helpAndAccount(loggedIn: true),
        const SizedBox(height: 14),
        AcActionCard('Log out', onTap: _logout),
        if ((user.username ?? '').isNotEmpty) DsFootnote('MediSlash ID: ${user.username}'),
      ],
    );
  }
}
