import 'package:medislashapk/core/routing/pending_link.dart';
import 'package:medislashapk/features/home/presentation/web_landing_screen.dart';
import 'package:medislashapk/features/account/presentation/upload_file_screen.dart';
import 'package:medislashapk/features/book/presentation/check_in_screen.dart';
import 'package:medislashapk/features/book/presentation/question_screens.dart';
import 'package:medislashapk/features/account/presentation/appearance_screen.dart';
import 'package:medislashapk/features/map/presentation/map_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:medislashapk/core/config/app_config.dart';
import 'package:medislashapk/core/config/app_update.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/features/labs/data/lab_coupon.dart' show PendingLabCoupon;
import 'package:medislashapk/features/account/presentation/account_parity_screens.dart';
import 'package:medislashapk/features/account/presentation/account_screens.dart';
import 'package:medislashapk/features/account/presentation/edit_profile_screen.dart';
import 'package:medislashapk/features/account/presentation/second_opinion_screen.dart';
import 'package:medislashapk/features/account/presentation/wallet_screen.dart';
import 'package:medislashapk/features/auth/presentation/auth_screens.dart';
import 'package:medislashapk/features/book/presentation/appointment_screens.dart';
import 'package:medislashapk/features/book/presentation/video_precall_screen.dart';
import 'package:medislashapk/features/book/presentation/appointments_hub_screen.dart';
import 'package:medislashapk/features/book/presentation/book_screens.dart';
import 'package:medislashapk/features/book/presentation/doctor_detail_screen.dart';
import 'package:medislashapk/features/book/presentation/hospital_detail_screen.dart';
import 'package:medislashapk/features/cms/presentation/cms_screens.dart';
import 'package:medislashapk/features/help/presentation/contact_screen.dart';
import 'package:medislashapk/features/help/presentation/faq_screen.dart';
import 'package:medislashapk/features/help/presentation/help_screen.dart';
import 'package:medislashapk/features/home/presentation/city_screens.dart';
import 'package:medislashapk/features/home/presentation/home_screen.dart';
import 'package:medislashapk/features/labs/presentation/labs_screens.dart';
import 'package:medislashapk/features/labs/presentation/lab_search_screen.dart';
import 'package:medislashapk/features/notifications/presentation/notifications_screen.dart';
import 'package:medislashapk/features/search/presentation/search_screen.dart';
import 'package:medislashapk/features/services/presentation/ambulance_screen.dart';
import 'package:medislashapk/features/services/presentation/home_care_screen.dart';
import 'package:medislashapk/features/services/presentation/services_screens.dart';
import 'package:medislashapk/features/onboarding/data/onboarding_providers.dart';
import 'package:medislashapk/features/onboarding/presentation/onboarding_screen.dart';
import 'package:medislashapk/features/shell/presentation/main_shell_screen.dart';
import 'package:medislashapk/features/account/presentation/health_records_screen.dart';
import 'package:medislashapk/features/book/presentation/doctor_comparison.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();
final _shellNavigatorHomeKey = GlobalKey<NavigatorState>(debugLabel: 'shellHome');
final _shellNavigatorDoctorsKey = GlobalKey<NavigatorState>(debugLabel: 'shellDoctors');
final _shellNavigatorLabsKey = GlobalKey<NavigatorState>(debugLabel: 'shellLabs');
final _shellNavigatorHospitalsKey = GlobalKey<NavigatorState>(debugLabel: 'shellHospitals');
final _shellNavigatorMapKey = GlobalKey<NavigatorState>(debugLabel: 'shellMap');

final appRouterProvider = Provider<GoRouter>((ref) {
  // Do NOT watch authStateProvider here — recreating GoRouter on login
  // resets navigation to /splash and drops the user back at home.
  final maintenance = ref.watch(maintenanceEnabledProvider);
  final forceUpdate = ref.watch(forceUpdateRequiredProvider);
  final onboardingDone = ref.watch(onboardingDoneProvider);
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: onboardingDone ? RoutePaths.home : RoutePaths.onboarding,
    redirect: (context, state) {
      final path = state.uri.path;
      // Splash removed — never park users on the old preloader route.
      if (path == '/splash') return RoutePaths.home;
      if (forceUpdate && path != RoutePaths.forceUpdate) {
        return RoutePaths.forceUpdate;
      }
      if (maintenance && path != RoutePaths.maintenance && path != RoutePaths.forceUpdate) {
        return RoutePaths.maintenance;
      }
      // First-launch walkthrough — once only.
      if (!onboardingDone && path != RoutePaths.onboarding) {
        if (path != RoutePaths.home) PendingLink.keep(state.uri.toString());
        return RoutePaths.onboarding;
      }
      if (onboardingDone && path == RoutePaths.onboarding) {
        return RoutePaths.home;
      }
      return null;
    },
    routes: [
      GoRoute(path: '/splash', redirect: (_, __) => RoutePaths.home),
      GoRoute(path: RoutePaths.onboarding, builder: (_, __) => const OnboardingScreen()),
      GoRoute(path: RoutePaths.maintenance, builder: (_, __) => const MaintenanceScreen()),
      GoRoute(path: RoutePaths.forceUpdate, builder: (_, __) => const ForceUpdateScreen()),
      GoRoute(path: RoutePaths.error, builder: (_, state) => AppErrorScreen(message: state.uri.queryParameters['message'])),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => MainShellScreen(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            navigatorKey: _shellNavigatorHomeKey,
            routes: [
              GoRoute(path: RoutePaths.home, builder: (_, __) => const HomeScreen()),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _shellNavigatorDoctorsKey,
            routes: [
              GoRoute(path: RoutePaths.doctors, builder: (_, __) => const DoctorsScreen()),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _shellNavigatorMapKey,
            routes: [
              GoRoute(path: RoutePaths.map, builder: (_, __) => const MapScreen()),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _shellNavigatorLabsKey,
            routes: [
              GoRoute(path: RoutePaths.diagnostics, builder: (_, __) => const DiagnosticCentresScreen()),
            ],
          ),
          // Hospitals tab.
          StatefulShellBranch(
            navigatorKey: _shellNavigatorHospitalsKey,
            routes: [
              GoRoute(path: RoutePaths.hospitals, builder: (_, __) => const HospitalsScreen()),
            ],
          ),
        ],
      ),
      GoRoute(path: RoutePaths.specialities, builder: (_, _) => const SpecialitiesScreen()),
      GoRoute(path: RoutePaths.search, builder: (_, state) => SearchScreen(initialQuery: state.uri.queryParameters['q'])),
      GoRoute(path: RoutePaths.profile, builder: (_, __) => const ProfileScreen()),
      GoRoute(path: RoutePaths.appearance, builder: (_, __) => const AppearanceScreen()),
      GoRoute(
        path: RoutePaths.login,
        builder: (_, state) => LoginScreen(
          redirect: state.uri.queryParameters['redirect'] ?? state.uri.queryParameters['ref'],
        ),
      ),
      GoRoute(
        path: '/Login',
        redirect: (_, state) => '${RoutePaths.login}${state.uri.query.isNotEmpty ? '?${state.uri.query}' : ''}',
      ),
      GoRoute(
        path: RoutePaths.signup,
        builder: (_, state) => SignupScreen(
          redirect: state.uri.queryParameters['redirect'],
          goBack: state.uri.queryParameters['back'] == '1',
        ),
      ),
      GoRoute(
        path: RoutePaths.doctor,
        builder: (_, state) => DoctorDetailScreen(
          doctorId: state.pathParameters['id']!,
          initialType: state.uri.queryParameters['type'],
        ),
      ),
      GoRoute(
        path: RoutePaths.bookAppointment,
        builder: (_, state) => AppointmentFlowScreen(
          doctorId: state.uri.queryParameters['doctorId'],
          initialType: state.uri.queryParameters['type'],
          initialClinicId: state.uri.queryParameters['clinicId'],
          initialDate: state.uri.queryParameters['date'],
        ),
      ),
      GoRoute(
        path: RoutePaths.appointmentSuccess,
        builder: (_, state) => AppointmentSuccessScreen(appointmentId: state.pathParameters['id']!),
      ),
      GoRoute(path: RoutePaths.departments, builder: (_, __) => const DepartmentsScreen()),
      GoRoute(
        path: RoutePaths.department,
        builder: (_, state) => DepartmentScreen(slug: state.pathParameters['slug']!),
      ),
      GoRoute(
        path: RoutePaths.hospital,
        builder: (_, state) => HospitalDetailScreen(hospitalId: state.pathParameters['id']!, query: state.uri.queryParameters['q'] ?? ''),
      ),
      GoRoute(
        path: RoutePaths.hospitalOrg,
        builder: (_, state) => HospitalOrgScreen(slug: state.pathParameters['organisationSlug']!, query: state.uri.queryParameters['q'] ?? ''),
      ),
      GoRoute(path: RoutePaths.appointments, builder: (_, __) => const AppointmentsHubScreen()),
      GoRoute(
        path: RoutePaths.notifications,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, __) => const NotificationsScreen(),
      ),
      GoRoute(
        path: RoutePaths.appointmentVideoCall,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) => VideoPrecallScreen(appointmentId: state.pathParameters['id']!),
      ),
      GoRoute(path: '/appointment/:id/invoice', builder: (_, state) => AppointmentInvoiceScreen(appointmentId: state.pathParameters['id']!)),
      GoRoute(
        path: RoutePaths.appointmentDetail,
        builder: (_, state) => AppointmentDetailScreen(appointmentId: state.pathParameters['id']!),
      ),
      GoRoute(path: RoutePaths.labSearch, builder: (_, state) => LabSearchScreen(query: state.uri.queryParameters['q'] ?? '')),
      GoRoute(
        path: RoutePaths.labTests,
        // A search word opens the "labs that offer it" results; no word keeps the browse page.
        builder: (_, state) {
          final q = (state.uri.queryParameters['q'] ?? '').trim();
          return q.length >= 2 ? LabSearchScreen(query: q) : LabTestsScreen(initialQuery: q);
        },
      ),
      GoRoute(
        path: RoutePaths.labTestDetail,
        builder: (_, state) => LabTestDetailScreen(testId: state.pathParameters['id']!, centreId: state.uri.queryParameters['centre']),
      ),
      GoRoute(path: RoutePaths.diagnosticBrands, builder: (_, __) => const LabBrandsScreen()),
      GoRoute(
        path: RoutePaths.diagnosticReport,
        builder: (_, state) => DiagnosticReportScreen(orderId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: RoutePaths.hospitalDoctors,
        builder: (_, state) => HospitalDoctorsScreen(hospitalId: state.pathParameters['id']!, department: state.uri.queryParameters['department'], query: state.uri.queryParameters['q'] ?? ''),
      ),
      GoRoute(
        path: RoutePaths.diagnosticsOrg,
        builder: (_, state) => DiagnosticOrgCentresScreen(slug: state.pathParameters['organisationSlug']!, query: state.uri.queryParameters['q'] ?? ''),
      ),
      GoRoute(
        path: RoutePaths.diagnosticCentre,
        builder: (_, state) => DiagnosticCentreDetailScreen(centreId: state.pathParameters['id']!, query: state.uri.queryParameters['q'] ?? ''),
      ),
      // A shared coupon link: keep the code, the next lab checkout applies it.
      GoRoute(
        path: '/coupon/:code',
        redirect: (_, state) {
          PendingLabCoupon.code = state.pathParameters['code'];
          return RoutePaths.diagnostics;
        },
      ),
      GoRoute(path: RoutePaths.diagnosticsCart, builder: (_, __) => const DiagnosticsCartScreen()),
      GoRoute(path: RoutePaths.diagnosticsCheckout, builder: (_, __) => const DiagnosticsCheckoutScreen()),
      GoRoute(
        path: RoutePaths.diagnosticsBookAppointment,
        builder: (_, state) => DiagnosticsBookVisitScreen(
          orderId: state.uri.queryParameters['orderId'],
          centreId: state.uri.queryParameters['centreId'],
        ),
      ),
      GoRoute(
        path: RoutePaths.diagnosticsOrderSuccess,
        builder: (_, state) => DiagnosticOrderSuccessScreen(orderId: state.pathParameters['id']!),
      ),
      GoRoute(path: RoutePaths.diagnosticOrders, builder: (_, __) => const DiagnosticOrdersScreen()),
      GoRoute(
        path: RoutePaths.diagnosticOrderDetail,
        builder: (_, state) => DiagnosticOrderDetailScreen(orderId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: RoutePaths.diagnosticAppointmentDetail,
        builder: (_, state) => DiagnosticAppointmentDetailScreen(appointmentId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: RoutePaths.diagnosticInvoice,
        builder: (_, state) => DiagnosticInvoiceScreen(orderId: state.pathParameters['id']!),
      ),
      GoRoute(path: RoutePaths.familyMembers, builder: (_, __) => const FamilyMembersScreen()),
      GoRoute(
        path: RoutePaths.familyMember,
        builder: (_, state) => FamilyMemberScreen(memberId: state.pathParameters['id']!, edit: state.uri.queryParameters['edit'] == '1'),
      ),
      GoRoute(path: RoutePaths.editProfile, builder: (_, __) => const EditProfileScreen()),
      GoRoute(path: RoutePaths.wallet, builder: (_, __) => const WalletScreen()),
      GoRoute(path: RoutePaths.walletAdd, builder: (_, __) => const AddMoneyScreen()),
      GoRoute(path: RoutePaths.vitals, builder: (_, state) => VitalsHubScreen(initialMemberId: state.uri.queryParameters['member'])),
      GoRoute(
        path: RoutePaths.vitalsNew,
        builder: (_, state) => NewVitalScreen(memberId: state.uri.queryParameters['member'], initialType: state.uri.queryParameters['type']),
      ),
      GoRoute(
        path: RoutePaths.vitalsBloodPressure,
        builder: (_, __) => const VitalsHubScreen(initialType: 'Blood Pressure'),
      ),
      GoRoute(
        path: RoutePaths.vitalsBloodSugar,
        builder: (_, __) => const VitalsHubScreen(initialType: 'Sugar'),
      ),
      GoRoute(
        path: RoutePaths.vitalsWeight,
        builder: (_, __) => const VitalsHubScreen(initialType: 'Weight'),
      ),
      GoRoute(
        path: RoutePaths.vitalsTemperature,
        builder: (_, __) => const VitalsHubScreen(initialType: 'Temperature'),
      ),
      GoRoute(
        path: RoutePaths.vitalsSpo2,
        builder: (_, __) => const VitalsHubScreen(initialType: 'SpO2'),
      ),
      GoRoute(path: RoutePaths.prescriptions, builder: (_, __) => const PrescriptionsScreen()),
      GoRoute(
        path: RoutePaths.prescriptionView,
        builder: (_, state) => PrescriptionViewScreen(prescriptionId: state.pathParameters['id']!),
      ),
      GoRoute(path: RoutePaths.uploadFile, builder: (_, _) => const UploadFileScreen()),
      GoRoute(path: RoutePaths.appointmentCheckIn, builder: (_, state) => CheckInScreen(appointmentId: state.pathParameters['id']!)),
      GoRoute(path: RoutePaths.files, builder: (_, __) => const FilesScreen()),
      GoRoute(path: RoutePaths.healthRecords, builder: (_, __) => const HealthRecordsScreen()),
      GoRoute(path: RoutePaths.compareDoctors, builder: (_, __) => const DoctorComparisonScreen()),
      GoRoute(path: RoutePaths.myDoctorQuestions, builder: (_, __) => const MyQuestionsScreen()),
      GoRoute(
        path: RoutePaths.myDoctorQuestionThread,
        builder: (_, state) => QuestionThreadScreen(threadId: state.pathParameters['threadId']!, specialist: false),
      ),
      GoRoute(path: RoutePaths.askSpecialist, builder: (_, __) => const AskQuestionScreen()),
      GoRoute(
        path: RoutePaths.askSpecialistThread,
        builder: (_, state) => QuestionThreadScreen(threadId: state.pathParameters['threadId']!, specialist: true),
      ),
      GoRoute(path: RoutePaths.secondOpinion, builder: (_, __) => const SecondOpinionScreen()),
      GoRoute(path: RoutePaths.ambulance, builder: (_, __) => const AmbulanceServiceScreen()),
      GoRoute(path: RoutePaths.homeCare, builder: (_, __) => const HomeCareHubScreen()),
      GoRoute(
        path: RoutePaths.homeCareService,
        builder: (_, state) => HomeCareRequestScreen(
          serviceType: state.pathParameters['serviceType'] ?? 'nursing',
        ),
      ),
      GoRoute(path: '/doctors/:landingSlug', builder: (_, state) => WebLandingScreen(slug: state.pathParameters['landingSlug']!)),
      GoRoute(path: RoutePaths.help, builder: (_, __) => const HelpScreen()),
      GoRoute(path: RoutePaths.contactUs, builder: (_, state) => ContactUsScreen(subject: state.uri.queryParameters['subject'])),
      GoRoute(path: RoutePaths.faq, builder: (_, __) => const FaqScreen()),
      GoRoute(path: RoutePaths.deleteAccount, builder: (_, __) => const DeleteAccountScreen()),
      GoRoute(
        path: RoutePaths.cityLanding,
        builder: (_, state) => CityPageScreen(citySlug: state.pathParameters['citySlug']!),
      ),
      GoRoute(path: RoutePaths.aboutUs, builder: (_, __) => const CmsWebViewScreen(pageId: 1, title: 'About us')),
      GoRoute(path: RoutePaths.privacyPolicy, builder: (_, __) => const CmsWebViewScreen(pageId: 2, title: 'Privacy policy')),
      GoRoute(path: RoutePaths.terms, builder: (_, __) => const CmsWebViewScreen(pageId: 3, title: 'Terms and conditions')),
      GoRoute(path: RoutePaths.paymentPolicy, builder: (_, __) => const CmsWebViewScreen(pageId: 4, title: 'Payment policy')),
      GoRoute(path: RoutePaths.legal, builder: (_, __) => const LegalScreen()),
      GoRoute(path: RoutePaths.legalNotice, builder: (_, __) => const CmsWebViewScreen(pageId: 5, title: 'Legal notice')),
      GoRoute(path: RoutePaths.products, builder: (_, __) => const LegacyProductsScreen()),
      GoRoute(
        path: RoutePaths.productDetail,
        builder: (_, state) => LegacyProductDetailScreen(productId: state.pathParameters['id']!),
      ),
      GoRoute(path: RoutePaths.cart, builder: (_, __) => const LegacyCartScreen()),
      GoRoute(path: RoutePaths.orders, builder: (_, __) => const LegacyOrdersScreen()),
      GoRoute(
        path: RoutePaths.orderDetail,
        builder: (_, state) => LegacyOrderDetailScreen(orderId: state.pathParameters['id']!),
      ),
    ],
    errorBuilder: (_, __) => const NotFoundScreen(),
  );
});
