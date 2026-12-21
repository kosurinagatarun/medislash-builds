import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/api/website_api.dart';
import 'package:medislashapk/core/bootstrap/app_bootstrap.dart';
import 'package:medislashapk/core/location/selected_city_provider.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/core/config/app_config.dart';
import 'package:medislashapk/features/labs/data/lab_catalog_logic.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/collection_otp_card.dart';

export 'package:medislashapk/features/labs/presentation/diagnostics_cart_checkout.dart'
    show DiagnosticsCartScreen, DiagnosticsCheckoutScreen;
export 'package:medislashapk/features/labs/presentation/lab_centre_screen.dart' show DiagnosticCentreDetailScreen, showPackageIncludedSheet;
export 'package:medislashapk/features/labs/presentation/lab_list_screens.dart' show DiagnosticCentresScreen, DiagnosticOrgCentresScreen, LabBrandsScreen;
export 'package:medislashapk/features/labs/presentation/lab_order_screens.dart'
    show DiagnosticAppointmentDetailScreen, DiagnosticOrderDetailScreen, DiagnosticOrderSuccessScreen, DiagnosticOrdersScreen, DiagnosticReportScreen, DiagnosticsBookVisitScreen;
export 'package:medislashapk/features/labs/presentation/lab_tests_screens.dart' show LabTestDetailScreen, LabTestsScreen;

final diagnosticCentresProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  await ref.watch(appBootstrapProvider.future);
  final city = ref.read(selectedCityProvider);
  return WebsiteApi.getList(
    ref,
    ApiEndpoints.diagnosticCentres,
    query: {'status': 'approved', 'city_id': '${city.id}'},
  );
});

final localitiesProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  await ref.watch(appBootstrapProvider.future);
  final city = ref.read(selectedCityProvider);
  try {
    return await WebsiteApi.getList(
      ref,
      'public/localities',
      query: {'city_id': '${city.id}'},
    );
  } catch (_) {
    return const [];
  }
});

final diagnosticCentreDetailProvider =
    FutureProvider.family<Map<String, dynamic>, String>((ref, id) async {
      final res = await ref
          .read(apiClientProvider)
          .get('${ApiEndpoints.diagnosticCentres}/$id');
      return res.mapData ?? {};
    });

final labTestsCatalogProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  final res = await ref.read(apiClientProvider).get(ApiEndpoints.getLabTests);
  return res.listData;
});

final labTestCatalogDetailProvider =
    FutureProvider.family<Map<String, dynamic>, String>((ref, id) async {
      final res = await ref
          .read(apiClientProvider)
          .get('${ApiEndpoints.getLabTests}/$id');
      final map = res.mapData;
      if (map != null && map.isNotEmpty) return map;
      final list = await ref.read(labTestsCatalogProvider.future);
      for (final item in list) {
        if ('${item['id']}' == id) return item;
      }
      return {};
    });

final diagnosticTestsProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  final res = await ref
      .read(apiClientProvider)
      .get(ApiEndpoints.diagnosticTests);
  return res.listData;
});

final diagnosticTestDetailProvider =
    FutureProvider.family<Map<String, dynamic>, String>((ref, id) async {
      final res = await ref
          .read(apiClientProvider)
          .get('${ApiEndpoints.diagnosticTests}/$id');
      return res.mapData ?? {};
    });

final diagnosticOrdersProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  final user = ref.watch(authStateProvider).user;
  if (user == null) return const [];
  final res = await ref
      .read(apiClientProvider)
      .get('${ApiEndpoints.diagnosticOrders}?mine=1', auth: true);
  return res.listData;
});

final diagnosticOrderDetailProvider =
    FutureProvider.autoDispose.family<Map<String, dynamic>, String>((ref, id) async {
      final res = await ref
          .read(apiClientProvider)
          .get('${ApiEndpoints.diagnosticOrders}/$id', auth: true);
      return res.mapData ?? {};
    });

final diagnosticAppointmentDetailProvider =
    FutureProvider.family<Map<String, dynamic>, String>((ref, id) async {
      final res = await ref
          .read(apiClientProvider)
          .get('${ApiEndpoints.diagnosticAppointments}/$id', auth: true);
      return res.mapData ?? {};
    });

final diagnosticOrgCentresProvider =
    FutureProvider.family<
      ({Map<String, dynamic> org, List<Map<String, dynamic>> centres}),
      String
    >((ref, slug) async {
      await ref.watch(appBootstrapProvider.future);
      final city = ref.read(selectedCityProvider);
      Map<String, dynamic> org = {};
      try {
        org = await WebsiteApi.getMap(
          ref,
          'public/diagnostic-organisations/$slug',
          query: {'city_id': '${city.id}'},
        );
      } catch (_) {}
      final centres = await WebsiteApi.getList(
        ref,
        ApiEndpoints.diagnosticCentres,
        query: {
          'status': 'approved',
          'city_id': '${city.id}',
          'organisation_slug': slug,
        },
      );
      if (org.isEmpty && centres.isNotEmpty) {
        org =
            labOrganisation(centres.first) ??
            {'name': labCentreName(centres.first), 'slug': slug};
      }
      return (org: org, centres: centres);
    });

final class DiagnosticInvoiceScreen extends ConsumerWidget {
  const DiagnosticInvoiceScreen({super.key, required this.orderId});
  final String orderId;

  double _money(dynamic v) => double.tryParse('$v') ?? 0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(diagnosticOrderDetailProvider(orderId));
    final config = ref.watch(appConfigProvider).valueOrNull;
    final issuerName = configValue(
      config,
      'medislash_legal_name',
      configValue(config, 'clinic_name', 'Medislash'),
    );
    final issuerAddress = configValue(
      config,
      'medislash_address',
      configValue(config, 'address'),
    );
    final issuerPhone = configValue(
      config,
      'medislash_phone',
      configValue(config, 'phone'),
    );
    final issuerEmail = configValue(config, 'email');

    return detail.when(
      loading: () =>
          const MedislashScaffold(title: 'Receipt', body: LoadingView()),
      error: (e, _) => MedislashScaffold(
        title: 'Receipt',
        body: ErrorStateView(message: e.toString()),
      ),
      data: (order) {
        final items =
            (order['items'] as List?)
                ?.whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList() ??
            const <Map<String, dynamic>>[];
        final patient = order['patient'] is Map
            ? Map<String, dynamic>.from(order['patient'] as Map)
            : null;
        final centre = order['diagnostic_centre'] is Map
            ? Map<String, dynamic>.from(order['diagnostic_centre'] as Map)
            : null;
        final labTitle =
            centre?['name']?.toString() ??
            order['diagnostic_centre_name']?.toString() ??
            'Diagnostic Lab';
        final patientName = patient != null
            ? '${patient['f_name'] ?? ''} ${patient['l_name'] ?? ''}'.trim()
            : (order['patient_name']?.toString() ?? '—');
        final created = DateTime.tryParse(
          order['created_at']?.toString() ?? '',
        );
        final orderNo =
            order['order_number']?.toString() ??
            'MDSH${order['id'] ?? orderId}';
        final paymentMode = order['payment_mode']?.toString() == 'online'
            ? 'online'
            : 'offline';
        final payAtLab = items.fold<double>(
          0,
          (sum, i) => sum + _money(i['subtotal'] ?? i['lab_price']),
        );
        final serviceSubtotal = order['service_subtotal'] != null
            ? _money(order['service_subtotal'])
            : payAtLab;
        final platformFee = order['medislash_platform_fee_inr'] != null
            ? _money(order['medislash_platform_fee_inr'])
            : paymentMode == 'online'
            ? _money(order['platform_fee'] ?? order['total_amount'])
            : 0.0;
        final paymentStatus = (order['payment_status']?.toString() ?? 'pending')
            .toLowerCase();
        final isPaid = paymentStatus == 'paid';
        final collectionType =
            order['collection_type']?.toString() == 'home_collection'
            ? 'Home collection'
            : 'Lab visit';

        return MedislashScaffold(
          title: 'Receipt',
          actions: [
            IconButton(
              tooltip: 'Back to order',
              icon: const Icon(Icons.receipt_long_outlined),
              onPressed: () => context.push('/diagnostics/orders/$orderId'),
            ),
          ],
          body: ListView(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 28),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.divider),
                  boxShadow: AppShadows.soft,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                issuerName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                              if (issuerAddress.isNotEmpty)
                                Text(
                                  issuerAddress,
                                  style: TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 12,
                                    height: 1.35,
                                  ),
                                ),
                              if (issuerPhone.isNotEmpty ||
                                  issuerEmail.isNotEmpty)
                                Text(
                                  [
                                    issuerPhone,
                                    issuerEmail,
                                  ].where((e) => e.isNotEmpty).join(' · '),
                                  style: TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 12,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Text(
                              'RECEIPT',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                letterSpacing: 0.6,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              orderNo,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              created == null
                                  ? ''
                                  : DateFormat('dd MMM yyyy').format(created),
                              style: TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'DIAGNOSTIC CENTRE',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textMuted,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                labTitle,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                ),
                              ),
                              if ((centre?['address'] ?? '')
                                  .toString()
                                  .isNotEmpty)
                                Text(
                                  '${centre!['address']}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textMuted,
                                    height: 1.35,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'PATIENT',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textMuted,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                patientName.isEmpty ? '—' : patientName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                ),
                              ),
                              if ((patient?['phone'] ??
                                      order['patient_phone']) !=
                                  null)
                                Text(
                                  'Tel: ${patient?['phone'] ?? order['patient_phone']}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        SizedBox(
                          width: 28,
                          child: Text(
                            '#',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'Test / package',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ),
                        Text(
                          'Price',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 12),
                    if (items.isEmpty)
                      Text(
                        'No line items',
                        style: TextStyle(color: AppColors.textMuted),
                      )
                    else
                      for (var i = 0; i < items.length; i++) ...[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 28,
                              child: Text(
                                '${i + 1}',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                items[i]['test_name']?.toString() ??
                                    (items[i]['test'] is Map
                                        ? (items[i]['test'] as Map)['test_name']
                                              ?.toString()
                                        : null) ??
                                    '—',
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.3,
                                ),
                              ),
                            ),
                            Text(
                              '₹${_money(items[i]['lab_price'] ?? items[i]['subtotal']).toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                        if (i != items.length - 1) const Divider(height: 14),
                      ],
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(),
                    ),
                    Text(
                      'PAYMENT SUMMARY',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textMuted,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'At diagnostic centre',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 6),
                              _MoneyRow(
                                label: 'Amount due at centre',
                                value: serviceSubtotal,
                                bold: true,
                              ),
                              _MoneyRow(
                                label: 'Tests / packages',
                                value: serviceSubtotal,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Paid to Medislash',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 6),
                              _MoneyRow(
                                label: 'Platform fee',
                                value: paymentMode == 'online'
                                    ? platformFee
                                    : 0.0,
                                bold: true,
                                note: paymentMode == 'online'
                                    ? (isPaid
                                          ? 'Received online'
                                          : 'Pending confirmation')
                                    : 'Not applicable',
                              ),
                              _TextRow(
                                label: 'Payment mode',
                                value: paymentMode == 'online'
                                    ? 'Online + pay at lab'
                                    : 'Pay at lab',
                              ),
                              _TextRow(
                                label: 'Payment status',
                                value: isPaid ? 'Paid' : 'Pending',
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (paymentMode == 'online') ...[
                      const SizedBox(height: 12),
                      Text(
                        'This receipt confirms the Medislash platform fee of ₹${platformFee.toStringAsFixed(2)}. '
                        'Test charges of ₹${serviceSubtotal.toStringAsFixed(2)} are payable directly at the diagnostic centre.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textMuted,
                          height: 1.35,
                        ),
                      ),
                    ],
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(),
                    ),
                    Text(
                      'COLLECTION DETAILS',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textMuted,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _TextRow(
                      label: 'Type',
                      value: collectionType,
                      boldValue: true,
                    ),
                    if ((order['collection_address'] ?? '')
                        .toString()
                        .isNotEmpty)
                      _TextRow(
                        label: 'Address',
                        value: '${order['collection_address']}',
                      ),
                    if ((order['collection_otp'] ?? '')
                        .toString()
                        .isNotEmpty) ...[
                      const SizedBox(height: 12),
                      CollectionOtpCard(otp: '${order['collection_otp']}'),
                    ],
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(),
                    ),
                    Text(
                      'Computer-generated receipt. No signature required.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => context.push('/diagnostics/orders/$orderId'),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Back to Order'),
              ),
            ],
          ),
        );
      },
    );
  }
}

final class _MoneyRow extends StatelessWidget {
  const _MoneyRow({
    required this.label,
    required this.value,
    this.bold = false,
    this.note,
  });
  final String label;
  final double value;
  final bool bold;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: 12.5,
      fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: style)),
              Text('₹${value.toStringAsFixed(2)}', style: style),
            ],
          ),
          if (note != null)
            Text(
              note!,
              style: TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
        ],
      ),
    );
  }
}

final class _TextRow extends StatelessWidget {
  const _TextRow({
    required this.label,
    required this.value,
    this.boldValue = false,
  });
  final String label;
  final String value;
  final bool boldValue;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: const TextStyle(fontSize: 12.5)),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: boldValue ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
