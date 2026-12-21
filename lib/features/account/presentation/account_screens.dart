import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/config/app_config.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';

export 'package:medislashapk/features/account/presentation/delete_account_screen.dart';
export 'package:medislashapk/features/account/presentation/documents_screens.dart' show FilesScreen, PrescriptionsScreen, PrescriptionViewScreen;
export 'package:medislashapk/features/account/presentation/family_screens.dart' show FamilyMembersScreen, FamilyMemberScreen;
export 'package:medislashapk/features/account/presentation/profile_screen.dart' show ProfileScreen;

final profileProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final user = ref.watch(authStateProvider).user;
  if (user == null) return {};
  final res = await ref.read(apiClientProvider).get('${ApiEndpoints.getUser}/${user.id}', auth: true);
  return res.mapData ?? user.raw;
});

final familyMembersProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final user = ref.watch(authStateProvider).user;
  if (user == null) return const [];
  final res = await ref.read(apiClientProvider).get('${ApiEndpoints.getFamilyMembers}/${user.id}', auth: true);
  return res.listData;
});

final doctorQuestionThreadProvider =
    FutureProvider.autoDispose.family<Map<String, dynamic>, String>((ref, threadId) async {
  ref.watch(authStateProvider.select((s) => s.user?.id));
  final res = await ref.read(apiClientProvider).get('${ApiEndpoints.doctorQuestionThread}/$threadId', auth: true);
  return res.mapData ?? {};
});

final faqListProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final res = await ref.read(apiClientProvider).get(
        ApiEndpoints.getFaq,
        query: {'status': 'active'},
      );
  return res.listData;
});

final cityLandingProvider =
    FutureProvider.family<Map<String, dynamic>, String>((ref, citySlug) async {
  final res = await ref.read(apiClientProvider).get('public/cities/slug/$citySlug');
  return res.mapData ?? {};
});

final vitalsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final user = ref.watch(authStateProvider).user;
  if (user == null) return const [];
  final res = await ref.read(apiClientProvider).get('${ApiEndpoints.getVitals}/${user.id}', auth: true);
  return res.listData;
});

final prescriptionsProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String>((ref, query) async {
  final user = ref.watch(authStateProvider).user;
  if (user == null) return const [];
  final res = await ref.read(apiClientProvider).get(
        ApiEndpoints.getPrescriptions,
        query: {'user_id': '${user.id}', if (query.trim().isNotEmpty) 'search': query.trim()},
        auth: true,
      );
  return res.listData;
});

final filesProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String>((ref, query) async {
  final user = ref.watch(authStateProvider).user;
  if (user == null) return const [];
  final res = await ref.read(apiClientProvider).get(
        ApiEndpoints.getFiles,
        query: {'user_id': '${user.id}', if (query.trim().isNotEmpty) 'search': query.trim()},
        auth: true,
      );
  return res.listData;
});

String patientFileUrl(Map<String, dynamic> file) {
  final raw = file['file']?.toString() ?? '';
  if (raw.startsWith('http')) return raw;
  return 'https://api.medislash.in/storage/$raw'.replaceAll('//storage', '/storage');
}

final doctorQuestionsProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  ref.watch(authStateProvider.select((s) => s.user?.id));
  final res = await ref.read(apiClientProvider).get(ApiEndpoints.myDoctorQuestions, auth: true);
  return res.listData;
});

final class CityLandingScreen extends ConsumerWidget {
  const CityLandingScreen({super.key, required this.citySlug});
  final String citySlug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final city = ref.watch(cityLandingProvider(citySlug));
    final brand = ref.watch(appNameProvider);
    return city.when(
      loading: () => const MedislashScaffold(title: 'City', body: LoadingView()),
      error: (e, _) => MedislashScaffold(
        title: 'City',
        body: ErrorStateView(
          message: e.toString(),
          onRetry: () => ref.invalidate(cityLandingProvider(citySlug)),
        ),
      ),
      data: (data) {
        final name = (data['name'] ?? data['city'] ?? citySlug).toString();
        final state = data['state']?.toString() ?? data['state_name']?.toString() ?? '';
        final subtitle = [
          if (state.isNotEmpty) state,
          'Book doctors, hospitals, and labs with $brand',
        ].join(' · ');
        return MedislashScaffold(
          title: name,
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Text(name, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.primary)),
              const SizedBox(height: 6),
              Text(subtitle, style: TextStyle(color: AppColors.textMuted, height: 1.35)),
              const SizedBox(height: 20),
              _CityCtaCard(
                icon: Icons.medical_services_outlined,
                title: 'Doctors in $name',
                subtitle: 'Find specialists and book appointments',
                onTap: () => context.push(RoutePaths.doctors),
              ),
              _CityCtaCard(
                icon: Icons.apartment_outlined,
                title: 'Hospitals in $name',
                subtitle: 'Browse clinics and hospital networks',
                onTap: () => context.push(RoutePaths.hospitals),
              ),
              _CityCtaCard(
                icon: Icons.biotech_outlined,
                title: 'Labs in $name',
                subtitle: 'Diagnostic centres, tests, and packages',
                onTap: () => context.push(RoutePaths.diagnostics),
              ),
              _CityCtaCard(
                icon: Icons.category_outlined,
                title: 'Departments',
                subtitle: 'Explore specialties available nearby',
                onTap: () => context.push(RoutePaths.departments),
              ),
            ],
          ),
        );
      },
    );
  }
}

final class _CityCtaCard extends StatelessWidget {
  const _CityCtaCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.divider),
              boxShadow: AppShadows.soft,
            ),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppColors.primaryBlue.withValues(alpha: 0.12),
                  child: Icon(icon, color: AppColors.primaryBlue),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(subtitle, style: TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: AppColors.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
