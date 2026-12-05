import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/bootstrap/app_bootstrap.dart';
import 'package:medislashapk/core/config/app_config.dart';
import 'package:medislashapk/core/location/selected_city_provider.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/book/data/book_providers.dart';
import 'package:medislashapk/features/book/presentation/appointment_screens.dart';
import 'package:medislashapk/features/home/presentation/widgets/home_design.dart';
import 'package:medislashapk/features/labs/presentation/labs_screens.dart' show diagnosticCentresProvider;
import 'package:medislashapk/features/home/presentation/widgets/home_sections.dart' show parsePromotedIds, filterHomepageLabs, orderByPromotedIds;
import 'package:medislashapk/features/home/presentation/widgets/visit_day.dart';
import 'package:medislashapk/features/notifications/presentation/notifications_screen.dart';
import 'package:medislashapk/shared/utils/city_picker.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/core/api/catalog_cache.dart';

final homeDataProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  var disposed = false;
  ref.onDispose(() => disposed = true);
  await ref.watch(appBootstrapProvider.future);
  final city = ref.read(selectedCityProvider);
  final cityId = '${city.id}';
  final config = ref.read(appConfigProvider).valueOrNull ?? const <Map<String, dynamic>>[];

  Future<List<Map<String, dynamic>>> safeList(String label, Future<List<Map<String, dynamic>>> request) async {
    try {
      return await request;
    } catch (e) {
      if (kDebugMode) debugPrint('Home/$label failed: $e');
      return const [];
    }
  }

  // Parallel fetches (website fires these together) — sequential awaits felt multi-second slow.
  final parallel = await Future.wait<List<Map<String, dynamic>>>([
    safeList(
      'departments',
      cachedList(ref, ApiEndpoints.getDepartmentsHome, query: {'city_id': cityId}),
    ),
    safeList(
      'hospitals',
      cachedList(ref, ApiEndpoints.getClinics, query: {
        'active': '1',
        'for_homepage': '1',
        'city_id': cityId,
      }),
    ),
    safeList(
      'doctors',
      cachedList(ref, ApiEndpoints.getDoctors, query: {
        'active': '1',
        'city_id': cityId,
        'for_homepage': '1',
        // Cap payload — API previously returned full city catalog (~3MB / 1.5k rows).
        'start': '0',
        'end': '8',
      }),
    ),
    safeList('banners', cachedList(ref, ApiEndpoints.getBanners)),
    safeList(
      'labs',
      cachedList(ref, ApiEndpoints.diagnosticCentres, query: {
        'status': 'approved',
        'for_homepage': '1',
        'city_id': cityId,
      }),
    ),
    safeList('partners', cachedList(ref, ApiEndpoints.publicPartnerLogos)),
    safeList('stories', cachedList(ref, ApiEndpoints.getTestimonials)),
  ]);

  final departments = parallel[0];
  final hospitals = parallel[1];
  final doctorsRaw = parallel[2];
  final doctors = doctorsRaw.length > 8 ? doctorsRaw.take(8).toList() : doctorsRaw;
  final banners = parallel[3];
  final promotedLabIds = parsePromotedIds(config, 'homepage_promoted_lab_ids');
  var labs = parallel[4];
  if (labs.isEmpty && promotedLabIds.isNotEmpty) {
    labs = filterHomepageLabs(
      orderByPromotedIds(parallel[4], promotedLabIds),
      promotedLabIds,
    );
  }
  // Skip sequential lab fallbacks on first paint — empty sections are fine.
  final partners = parallel[5];
  if (labs.length > 8) labs = labs.take(8).toList();

  if (kDebugMode) {
    debugPrint(
      'Home data loaded (city=${city.name}/$cityId): '
      'departments=${departments.length}, hospitals=${hospitals.length}, '
      'doctors=${doctors.length}, banners=${banners.length}, '
      'labs=${labs.length}, partners=${partners.length}',
    );
  }

  // Warm the full doctor catalog once home has painted, so Doctors opens at once.
  Future<void>.delayed(const Duration(milliseconds: 1500), () {
    if (!disposed) unawaited(ref.read(doctorsProvider.future).then((_) {}, onError: (_) {}));
  });

  if (departments.isEmpty && doctors.isEmpty && hospitals.isEmpty && labs.isEmpty) {
    throw ApiException('Could not load home content. Check your internet and retry.');
  }

  return {
    'departments': departments,
    'hospitals': hospitals,
    'doctors': doctors,
    'banners': banners,
    'labs': labs,
    'partners': partners,
    'stories': parallel[6],
    'config': config,
    'city': city,
  };
});

final class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

final class _HomeScreenState extends ConsumerState<HomeScreen> {
  /// Set when the patient asks for the full Home on the day of a visit.
  bool _fullHome = false;

  Future<void> _pickCity(BuildContext context, WidgetRef ref) async {
    await showCityPickerSheet(
      context,
      ref,
      onChanged: () {
        ref.invalidate(homeDataProvider);
        if (ref.read(authStateProvider).isLoggedIn) {
          ref.invalidate(appointmentsProvider);
        }
      },
    );
  }

  /// Opens partner profile links from the website marquee (`link_url`).
  void _openPartnerLink(BuildContext context, Map<String, dynamic> partner) {
    final raw = partner['link_url']?.toString().trim() ?? '';
    if (raw.isEmpty) return;
    var path = raw;
    final uri = Uri.tryParse(raw);
    if (uri != null && uri.hasScheme) {
      path = uri.path;
      if (uri.hasQuery) path = '$path?${uri.query}';
    }
    if (!path.startsWith('/')) path = '/$path';
    // App routes mirror website paths for hospitals / diagnostics.
    context.push(path);
  }

  @override
  Widget build(BuildContext context) {
    final ref = this.ref;
    final auth = ref.watch(authStateProvider);
    final homeAsync = ref.watch(homeDataProvider);
    final city = ref.watch(selectedCityProvider);
    final upcomingAsync = auth.isLoggedIn
        ? ref.watch(appointmentsProvider)
        : AsyncValue.data(const <Map<String, dynamic>>[]);

    final unread = auth.isLoggedIn ? (ref.watch(notificationDotStatusProvider).valueOrNull ?? false) : false;
    final name = auth.isLoggedIn ? auth.user!.displayName.trim() : '';
    final header = HomeHeader(
      greeting: name.isEmpty ? 'Welcome' : 'Hello, ${name.split(' ').first}',
      cityName: city.name,
      initials: name.isEmpty
          ? null
          : name.split(RegExp(r'\s+')).take(2).map((w) => w.characters.first.toUpperCase()).join(),
      unread: unread,
      onCity: () => _pickCity(context, ref),
      onSearch: () => context.push(RoutePaths.search),
      onProfile: () => context.push(auth.isLoggedIn ? RoutePaths.profile : RoutePaths.login),
      onNotifications: auth.isLoggedIn ? () => context.push(RoutePaths.notifications) : null,
    );

    final now = DateTime.now();
    final visit = nextVisit(upcomingAsync.valueOrNull ?? const [], now);
    final visitDay = visit != null && !_fullHome && visitIsToday(visit, now);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.primaryTint, AppColors.background, AppColors.background],
            stops: const [0.0, 0.4, 1.0],
          ),
        ),
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            ref.invalidate(homeDataProvider);
            if (auth.isLoggedIn) ref.invalidate(appointmentsProvider);
            await ref.read(homeDataProvider.future);
          },
          child: visitDay
              ? VisitDayHome(name: name.split(' ').first, appointment: visit, onShowHome: () => setState(() => _fullHome = true))
              : homeAsync.when(
            skipLoadingOnReload: true,
            loading: () => ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 16),
              children: [
                header,
                const ServiceMosaic(),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                  child: LinearProgressIndicator(minHeight: 2, color: AppColors.primary, backgroundColor: AppColors.primaryTint),
                ),
              ],
            ),
            error: (e, _) => ListView(
              children: [
                header,
                const SizedBox(height: 24),
                ErrorStateView(message: e.toString(), onRetry: () => ref.invalidate(homeDataProvider)),
              ],
            ),
            data: (data) {
              final departments = data['departments'] as List<Map<String, dynamic>>;
              final hospitals = data['hospitals'] as List<Map<String, dynamic>>;
              final doctors = data['doctors'] as List<Map<String, dynamic>>;
              final banners = data['banners'] as List<Map<String, dynamic>>;
              final labs = data['labs'] as List<Map<String, dynamic>>;
              final partners = data['partners'] as List<Map<String, dynamic>>;
              final stories = data['stories'] as List<Map<String, dynamic>>;
              final allDepartments = ref.watch(departmentsProvider).valueOrNull ?? departments;
              final allHospitals = ref.watch(clinicsProvider).valueOrNull;
              final allLabs = ref.watch(diagnosticCentresProvider).valueOrNull;
              final allDoctors = ref.watch(doctorsProvider).valueOrNull;
              final packages = labs.fold<double>(0, (best, l) => labPackagePercent(l) > best ? labPackagePercent(l) : best);

              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 20),
                children: [
                  header,
                  ServiceMosaic(doctorCount: allDoctors?.length, hospitalCount: allHospitals?.length, labCount: allLabs?.length, city: city.name),
                  if (visit != null)
                    VisitBar(
                      when: visitWhen(visit, now),
                      who: homeVisitDoctor(visit),
                      onTap: () => context.push('/appointment/${visit['id']}'),
                    ),
                  HomeBanners(published: banners, packagePercent: packages, cityName: city.name),
                  SymptomTiles(departments: allDepartments),
                  HomeOffers(opdPercent: bestDiscount(allHospitals ?? hospitals, 'opd_discount_percent'), packagePercent: packages),
                  TopHospitals(title: 'Top hospitals in ${city.name}', items: hospitals, partners: partners),
                  PartnerLogos(partners: partners, onTap: (partner) => _openPartnerLink(context, partner)),
                  TopDoctors(doctors: doctors, cityName: city.name),
                  HomeLabs(labs: labs),
                  const AmbulanceCard(),
                  const MoreCare(),
                  PatientStories(items: stories),
                  const HelpCard(),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

