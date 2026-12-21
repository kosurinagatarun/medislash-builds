import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/cart/cart_providers.dart';
import 'package:medislashapk/core/config/app_config.dart';
import 'package:medislashapk/core/config/platform_fee.dart';
import 'package:medislashapk/core/api/api_response.dart';
import 'package:medislashapk/core/payments/after_payment.dart';
import 'package:medislashapk/core/payments/payment_modes.dart';
import 'package:medislashapk/core/payments/payment_service.dart';
import 'package:medislashapk/features/labs/data/lab_coupon.dart';
import 'package:medislashapk/features/labs/presentation/lab_offers_sheet.dart';
import 'package:medislashapk/shared/widgets/design/coupon_box.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_icons.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/auth/presentation/login_dialog.dart';
import 'package:medislashapk/features/labs/data/lab_offerings_logic.dart';
import 'package:medislashapk/features/labs/presentation/lab_widgets.dart';
import 'package:medislashapk/features/labs/presentation/labs_screens.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/shared/widgets/page_parts.dart' show StateBody;

double _money(dynamic v) => double.tryParse('$v') ?? 0;

String _text(dynamic v) {
  final t = '${v ?? ''}'.trim();
  return t == 'null' ? '' : t;
}

List<Map<String, dynamic>> _maps(dynamic v) => v is List ? [for (final e in v) if (e is Map) Map<String, dynamic>.from(e)] : const [];

Map<String, dynamic>? _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : null;

List<Map<String, dynamic>> _orderItems(Map<String, dynamic> order) {
  final items = _maps(order['items']);
  return items.isNotEmpty ? items : _maps(order['tests']);
}

String _itemName(Map<String, dynamic> i) {
  for (final v in [i['test_name'], i['package_name'], _map(i['test'])?['test_name'], _map(i['package'])?['name'], i['name'], i['title']]) {
    if (_text(v).isNotEmpty) return niceTestName(_text(v));
  }
  return 'Test';
}

double _itemPrice(Map<String, dynamic> i) => _money(i['lab_price'] ?? i['subtotal'] ?? i['price']);

String _orderNumber(Map<String, dynamic> order, [String fallback = '']) {
  final n = _text(order['order_number'] ?? order['booking_reference']);
  return n.isNotEmpty ? n : 'MDSH${order['id'] ?? fallback}';
}

String _orderName(Map<String, dynamic> order) {
  final items = _orderItems(order);
  if (items.isEmpty) return 'Order ${_orderNumber(order)}';
  return items.length == 1 ? _itemName(items.first) : '${_itemName(items.first)} +${items.length - 1}';
}

String _labName(Map<String, dynamic> order) {
  final c = _map(order['diagnostic_centre']);
  if (c != null) {
    final org = _text(_map(c['organisation'])?['name']);
    final name = _text(c['name']);
    return [org, name].where((e) => e.isNotEmpty).toSet().join(', ');
  }
  return _text(order['diagnostic_centre_name'] ?? order['centre_name']);
}

/// Lab brand alone, for one-line rows; the branch when there is no brand.
String _labBrand(Map<String, dynamic> order) {
  final org = _text(_map(_map(order['diagnostic_centre'])?['organisation'])?['name']);
  return org.isNotEmpty ? org : _labName(order);
}

/// Branch under the brand, empty when the brand row already says it.
String _labBranch(Map<String, dynamic> order) {
  final name = _text(_map(order['diagnostic_centre'])?['name']);
  return name == _labBrand(order) ? '' : name;
}

String _day(dynamic raw, [String pattern = 'd MMM']) {
  final d = DateTime.tryParse(_text(raw));
  if (d == null) return _text(raw);
  return DateFormat(pattern).format(d.isUtc ? d.toLocal() : d);
}

const _stages = ['pending', 'accepted', 'sample_collected', 'in_process', 'report_ready', 'completed'];

({String label, DsTone tone}) orderStatus(Map<String, dynamic> order) {
  final raw = _text(order['status']).toLowerCase();
  return switch (raw) {
    '' || 'pending' => (label: 'Pending', tone: DsTone.blue),
    'accepted' => (label: 'Scheduled', tone: DsTone.blue),
    'sample_collected' => (label: 'Sample collected', tone: DsTone.blue),
    'in_process' => (label: 'Processing', tone: DsTone.blue),
    'report_ready' => (label: 'Report ready', tone: DsTone.green),
    'completed' => (label: 'Completed', tone: DsTone.green),
    'cancelled' => (label: 'Cancelled', tone: DsTone.danger),
    'rejected' => (label: 'Rejected', tone: DsTone.danger),
    _ => (label: '${raw[0].toUpperCase()}${raw.substring(1).replaceAll('_', ' ')}', tone: DsTone.neutral),
  };
}

Future<void> _directions(Map<String, dynamic>? centre, String address) async {
  final lat = centre?['latitude'] ?? centre?['lat'];
  final lng = centre?['longitude'] ?? centre?['lng'];
  final uri = lat != null && lng != null
      ? Uri.parse('https://www.google.com/maps?q=$lat,$lng')
      : (address.isNotEmpty ? Uri.parse('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(address)}') : null);
  if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
}

Widget _loginGate(BuildContext context, {required String title, required String message, required VoidCallback onLogin}) => DsScreen(
      title: title,
      children: [DsMessage(icon: Icons.lock_outline_rounded, title: message, child: DsButton('Login', onPressed: onLogin))],
    );

/// Visit bookings are only for labs that do not take direct test orders; anything unknown counts as not.
bool labTakesVisitBookings(Map<String, dynamic>? centre) {
  final direct = centre?['accepts_direct_test_orders'];
  return direct == false || direct == 0 || direct == '0';
}

/// The chosen tests, as one line per test for the booking notes.
String labVisitNotes(List<CartItem> cart) {
  if (cart.isEmpty) return '';
  final text = 'Tests requested:\n${cart.map((e) => '- ${e.name}${e.quantity > 1 ? ' x${e.quantity}' : ''}').join('\n')}';
  return text.length > 6000 ? text.substring(0, 6000) : text;
}

/// Book a visit at a centre that does not take direct orders.
final class DiagnosticsBookVisitScreen extends ConsumerStatefulWidget {
  const DiagnosticsBookVisitScreen({super.key, this.orderId, this.centreId});

  final String? orderId;
  final String? centreId;

  @override
  ConsumerState<DiagnosticsBookVisitScreen> createState() =>
      _DiagnosticsBookVisitScreenState();
}

final class _DiagnosticsBookVisitScreenState
    extends ConsumerState<DiagnosticsBookVisitScreen> {
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  String? _slot;
  String? _orderId;
  String? _centreId;
  bool _loading = false;

  /// Coupon the server accepted for this visit booking, and the offers list it came from.
  LabCouponQuote? _coupon;
  LabOffers? _offers;
  bool _offersLoading = false;
  bool _autoApplied = false;
  String _offersFor = '';

  @override
  void initState() {
    super.initState();
    _orderId = widget.orderId;
    _centreId = widget.centreId;
  }

  /// Asks the server which coupons work for a visit at this lab (it answers "off" until visit coupons are switched on).
  Future<void> _loadOffers(String centreId) async {
    if (_offersLoading || centreId == _offersFor) return;
    _offersLoading = true;
    _offersFor = centreId;
    final offers = await fetchLabOffers(ref, centreId: centreId, cart: const [], kind: 'visit');
    if (!mounted) return;
    setState(() {
      _offers = offers;
      _offersLoading = false;
      if (_coupon != null) _coupon = offers.offers.where((o) => o.eligible && o.code == _coupon!.code).firstOrNull?.toQuote();
      if (_coupon == null && !_autoApplied && offers.visitEnabled) {
        _autoApplied = true;
        _coupon = offers.best?.toQuote();
      }
    });
  }

  Future<void> _submit() async {
    final ok = await ensureLoggedInDialog(
      context,
      ref,
      signupRedirect: RoutePaths.diagnosticsBookAppointment,
    );
    if (!ok || !mounted) return;
    final user = ref.read(authStateProvider).user;
    if (user == null) return;
    if (_slot == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Select a time slot')));
      return;
    }
    final centreId = _centreId;
    if (centreId == null || centreId.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Select a lab / order')));
      return;
    }
    final platformFee = ref.read(diagnosticsPlatformFeeProvider);
    final payable = _coupon?.payable ?? platformFee;
    // The lab learns which tests are wanted from the notes, as on the website.
    final cart = ref.read(diagnosticsCartProvider);
    final fromCart = (_orderId == null || _orderId!.isEmpty) && cart.isNotEmpty && diagnosticsCartCentreId(cart) == centreId;
    final notes = fromCart ? labVisitNotes(cart) : '';
    setState(() => _loading = true);
    PaymentResult? paidWith;
    Map<String, dynamic>? sent;
    try {
      // The server accepts only exact source names, and the platform fee must be paid (or the lab must take pay-at-lab).
      final modes = await ref.read(paymentModesProvider.future);
      final online = modes.diagnosticsOnline || !modes.diagnosticsPayAtLab;
      final base = <String, dynamic>{
        'diagnostic_centre_id': centreId,
        'appointment_date': DateFormat('yyyy-MM-dd').format(_date),
        'time_slot': _slot,
        'appointment_type': 'Lab Visit',
        'user_id': user.id,
        ...bookingChannel(),
        if (_orderId != null && _orderId!.isNotEmpty) 'diagnostic_order_id': _orderId,
        if (notes.isNotEmpty) 'notes': notes,
      };
      Map<String, dynamic> body;
      if (online) {
        final paid = {
          ...base,
          'booking_payment_option': 'pay_platform_fee',
          'payment_status': 'Paid',
          'payment_method': 'Online',
          'total_amount': payable,
          if (_coupon != null) 'coupon_code': _coupon!.code,
        };
        sent = paid;
        final payment = await ref.read(cashfreePaymentServiceProvider).pay(amountInr: payable, paymentType: 'DiagnosticAppointment', payload: paid);
        paidWith = payment;
        body = {...paid, 'payment_transaction_id': payment.paymentTransactionId};
      } else {
        body = {...base, 'booking_payment_option': 'pay_at_lab'};
      }
      Future<ApiResponse> book() => ref.read(apiClientProvider).post(ApiEndpoints.diagnosticAppointments, auth: true, data: body);
      // Unpaid bookings are sent once: only a paid one is recognised and not repeated by the server.
      final res = paidWith == null ? await book() : await retryAfterPayment<ApiResponse>(book, done: (r) => r.isSuccessful, attempts: 5);
      if (!res.isSuccessful) {
        throw ApiException(res.message ?? 'Could not book visit');
      }
      final id = res.createdId ?? '0';
      if (fromCart) await ref.read(diagnosticsCartProvider.notifier).clear();
      if (!mounted) return;
      context.go('/diagnostics/appointments/$id');
    } catch (e) {
      final unconfirmed = e is PaymentUnconfirmedException ? e.cfOrderId : null;
      if (paidWith != null || unconfirmed != null) {
        await reportFailedBooking(
          ref,
          failureType: 'booking_after_payment',
          failureStage: 'booking',
          errorMessage: e.toString(),
          bookingType: 'DiagnosticAppointment',
          payload: sent,
          paymentId: paidWith?.paymentTransactionId,
          gatewayOrderId: paidWith?.cfOrderId ?? unconfirmed,
        );
      }
      if (mounted) {
        final text = paidWith == null ? e.toString() : 'Your payment was received but the visit is not confirmed yet. Check your lab visits before paying again.';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), duration: Duration(seconds: paidWith == null ? 4 : 10)));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool get _payAtLabOnly {
    final modes = ref.read(paymentModesProvider).valueOrNull;
    return modes != null && !modes.diagnosticsOnline && modes.diagnosticsPayAtLab;
  }

  String _payLabel() {
    if (_payAtLabOnly) return 'Confirm lab visit';
    final fee = ref.read(diagnosticsPlatformFeeProvider);
    return 'Pay ${rupees(_coupon?.payable ?? fee)} and confirm';
  }

  /// Offers, coupon box, banner and the amount to pay, shown only when the server takes coupons on visit bookings.
  List<Widget> _couponParts(String centreId) {
    ref.watch(paymentModesProvider);
    if (_payAtLabOnly) return const [];
    final fee = ref.watch(diagnosticsPlatformFeeProvider);
    final offers = _offers;
    final payable = _coupon?.payable ?? fee;
    return [
      if (offers != null && offers.visitEnabled) ...[
        const DsLabel('Coupon'),
        if (_coupon != null) LabSavedBanner(coupon: _coupon!),
        if (offers.offers.isNotEmpty)
          DsGroup(children: [
            DsRow(
              icon: Icons.local_offer_outlined,
              tone: DsTone.green,
              title: 'Offers for you',
              subtitle: offers.usable.isEmpty ? 'See what unlocks' : '${offers.usable.length} available · best saves ${rupees(offers.best?.discountTotal ?? 0)}',
              onTap: () => showLabOffersSheet(
                context,
                offers: offers,
                appliedCode: _coupon?.code,
                onApply: (o) => setState(() {
                  _coupon = o.toQuote();
                  _autoApplied = true;
                }),
              ),
            ),
          ]),
        const SizedBox(height: 10),
        CouponBox<LabCouponQuote>(
          appliedText: _coupon?.summary,
          check: (code) => checkLabCoupon(ref, code: code, centreId: centreId, kind: 'visit'),
          enabled: !_loading,
          onChanged: (c) => setState(() {
            _coupon = c;
            _autoApplied = true;
          }),
        ),
      ],
      const DsLabel('Pay online'),
      DsSummary(
        [
          ('Platform fee', rupees(fee)),
          if (_coupon != null && _coupon!.discount > 0) ('Coupon ${_coupon!.code}', '- ${rupees(_coupon!.discount)}'),
        ],
        totalLabel: 'Pay now',
        total: rupees(payable),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authStateProvider);
    if (!auth.isLoggedIn) {
      return _loginGate(context, title: 'Book lab visit', message: 'Sign in to book', onLogin: () async {
        await ensureLoggedInDialog(context, ref, signupRedirect: RoutePaths.diagnosticsBookAppointment);
      });
    }
    final orders = ref.watch(diagnosticOrdersProvider);
    final cart = ref.watch(diagnosticsCartProvider);
    final dateYmd = DateFormat('yyyy-MM-dd').format(_date);

    // Resolve centre from query, cart, or selected order.
    String? centreId = _centreId;
    if ((centreId == null || centreId.isEmpty) && cart.isNotEmpty) {
      centreId = diagnosticsCartCentreId(cart);
      if (centreId.isEmpty) centreId = null;
    }
    final items = orders.valueOrNull ?? const <Map<String, dynamic>>[];
    final today = DateTime.now();
    final dates = [for (var i = 0; i <= 60; i++) DateTime(today.year, today.month, today.day + i)];
    final hasCentre = centreId != null && centreId.isNotEmpty;
    if (hasCentre) {
      final id = centreId;
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadOffers(id));
    }
    final slots = hasCentre ? ref.watch(suggestedSlotsProvider(SuggestedSlotsQuery(centreId: centreId, dateYmd: dateYmd))) : null;

    if (orders.isLoading || orders.hasError || (!hasCentre && items.isEmpty && cart.isEmpty)) {
      return DsScreen(title: 'Book lab visit', children: [
        if (orders.isLoading)
          const ListShimmerLoader(shrinkWrap: true)
        else if (orders.hasError)
          ErrorStateView(message: '${orders.error}', onRetry: () => ref.invalidate(diagnosticOrdersProvider))
        else
          EmptyStateView(title: 'No diagnostic orders yet', subtitle: 'Place a lab order first, then schedule your visit.', actionLabel: 'Browse labs', onAction: () => context.go(RoutePaths.diagnostics)),
      ]);
    }

    void selectOrder(Map<String, dynamic>? o) => setState(() {
          _orderId = o == null ? null : '${o['id']}';
          final from = o?['diagnostic_centre_id'] ?? o?['centre_id'];
          if (from != null) _centreId = '$from';
          _slot = null;
        });

    return DsScreen(
      title: 'Collection time',
      bottom: DsButton(_payLabel(), loading: _loading, onPressed: _submit),
      children: [
        if (items.isNotEmpty) ...[
          const DsLabel('Order (optional)', top: 4),
          DsGroup(children: [
            DsRow(title: 'None, use the cart lab', selected: _orderId == null, onTap: () => selectOrder(null)),
            for (final o in items.take(5))
              DsRow(title: _orderName(o), subtitle: [_labName(o), orderStatus(o).label].where((e) => e.isNotEmpty).join(' · '), selected: _orderId == '${o['id']}', onTap: () => selectOrder(o)),
          ]),
        ],
        const DsLabel('Date', top: 14),
        DsDateStrip(dates: dates, selected: _date, onSelected: (d) => setState(() {
              _date = d;
              _slot = null;
            })),
        const SizedBox(height: 16),
        if (slots == null)
          Text('Select an order or add items from a lab first', style: TextStyle(color: AppColors.textMuted, fontSize: 13))
        else
          slots.when(
            loading: () => const LinearProgressIndicator(),
            error: (e, _) => Text('$e'),
            data: (r) => r.available.isEmpty
                ? Text('No slots left for this day. Pick another date.', style: TextStyle(color: AppColors.textMuted, fontSize: 13))
                : DaySlots(slots: r.available, selected: _slot, onSelected: (v) => setState(() => _slot = v)),
          ),
        if (hasCentre) ..._couponParts(centreId),
        const DsLabel('On the day'),
        const DsChecklist(['Keep your phone reachable', 'Show the collection code at the lab', "Follow the lab's instructions before the sample"]),
      ],
    );
  }
}

/// "Order placed".
final class DiagnosticOrderSuccessScreen extends ConsumerWidget {
  const DiagnosticOrderSuccessScreen({super.key, required this.orderId});
  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(diagnosticOrderDetailProvider(orderId)).valueOrNull ?? const <String, dynamic>{};
    final date = DateTime.tryParse(_text(order['collection_date']));
    final otp = _text(order['collection_otp']);
    final home = _text(order['collection_type']) == 'home_collection';
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go(RoutePaths.home);
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: DsWash(
          child: Column(children: [
            SafeArea(
              bottom: false,
              child: Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 6, 16, 0),
                  child: Semantics(
                    button: true,
                    label: 'Home',
                    child: DsCard(radius: 999, onTap: () => context.go(RoutePaths.home), child: SizedBox(width: 44, height: 44, child: Icon(AppIcons.home, size: 20, color: AppColors.primary))),
                  ),
                ),
              ),
            ),
            Expanded(
              child: StateBody(
                raised: true,
                title: 'Order placed',
                message: date == null
                    ? 'Diagnostic order #$orderId placed successfully.'
                    : '${home ? 'Your collection is scheduled for' : 'Your lab visit is scheduled for'} ${DateFormat('EEEE, d MMMM').format(date)}.',
                child: otp.isEmpty ? null : SizedBox(width: 307, child: CopyCode(otp)),
              ),
            ),
            DsBottomArea(child: DsButton('Track order', kind: DsButtonKind.success, onPressed: () => context.go('/diagnostics/orders/$orderId'))),
          ]),
        ),
      ),
    );
  }
}

/// Collection code; tap to copy.
final class CopyCode extends StatelessWidget {
  const CopyCode(this.code, {super.key});

  final String code;

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          Clipboard.setData(ClipboardData(text: code));
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Code copied')));
        },
        child: DsCodeBox(label: 'Collection code', code: code),
      );
}

/// "My lab orders".
final class DiagnosticOrdersScreen extends ConsumerStatefulWidget {
  const DiagnosticOrdersScreen({super.key});

  @override
  ConsumerState<DiagnosticOrdersScreen> createState() => _DiagnosticOrdersScreenState();
}

final class _DiagnosticOrdersScreenState extends ConsumerState<DiagnosticOrdersScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(authStateProvider).isLoggedIn) {
      return _loginGate(context, title: 'My lab orders', message: 'Login to view orders', onLogin: () => context.push(RoutePaths.login));
    }
    final orders = ref.watch(diagnosticOrdersProvider);
    return DsScreen(
      title: 'My lab orders',
      onRefresh: () async => ref.invalidate(diagnosticOrdersProvider),
      children: [
        const DsPromo(title: 'Track every sample', subtitle: 'From pickup to report', art: 'art_med'),
        const SizedBox(height: 10),
        ...orders.when(
          loading: () => const [ListShimmerLoader(itemCount: 3, shrinkWrap: true)],
          error: (e, _) => [ErrorStateView(message: '$e', onRetry: () => ref.invalidate(diagnosticOrdersProvider))],
          data: (all) {
            if (all.isEmpty) return [EmptyStateView(title: 'No diagnostic orders', actionLabel: 'Browse labs', onAction: () => context.go(RoutePaths.diagnostics))];
            final q = _search.text.trim().toLowerCase();
            final list = [
              for (final o in all)
                if (q.isEmpty || '${_orderNumber(o)} ${_orderName(o)} ${_labName(o)} ${orderStatus(o).label}'.toLowerCase().contains(q)) o,
            ];
            final again = <String, Map<String, dynamic>>{};
            for (final o in all) {
              final id = _text(o['diagnostic_centre_id'] ?? _map(o['diagnostic_centre'])?['id']);
              if (id.isNotEmpty && _labName(o).isNotEmpty) again.putIfAbsent(id, () => o);
            }
            return [
              if (all.length > 6) ...[SearchBox(controller: _search, hint: 'Search orders', onChanged: (_) => setState(() {})), const SizedBox(height: 10)],
              if (list.isEmpty)
                const EmptyStateView(title: 'No matching orders')
              else
                DsGroup(children: [
                  for (final (i, o) in list.indexed)
                    DsRow(
                      icon: Icons.science_outlined,
                      tone: i.isOdd ? DsTone.green : DsTone.blue,
                      title: _orderName(o),
                      subtitle: [
                        _labBrand(o),
                        _day(o['collection_date'] ?? o['created_at']),
                        if (const ['pending', 'unpaid'].contains(_text(o['payment_status']).toLowerCase())) 'Payment pending',
                      ].where((e) => e.isNotEmpty).join(' · '),
                      trailing: DsTag(orderStatus(o).label, tone: orderStatus(o).tone),
                      onTap: () => context.push('/diagnostics/orders/${o['id']}'),
                    ),
                ]),
              if (again.isNotEmpty) ...[
                const DsLabel('Order again'),
                DsGroup(children: [
                  for (final (i, e) in again.entries.take(3).indexed)
                    DsRow(
                      icon: Icons.science_outlined,
                      tone: i.isOdd ? DsTone.green : DsTone.blue,
                      title: _orderName(e.value),
                      subtitle: _labBrand(e.value),
                      onTap: () => context.push('/diagnostics/centres/${e.key}'),
                    ),
                ]),
              ],
            ];
          },
        ),
      ],
    );
  }
}

/// Order tracking.
final class DiagnosticOrderDetailScreen extends ConsumerWidget {
  const DiagnosticOrderDetailScreen({super.key, required this.orderId});
  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(diagnosticOrderDetailProvider(orderId));
    final order = detail.valueOrNull;
    if (order == null || order.isEmpty) {
      return DsScreen(title: 'Order', children: [
        if (detail.isLoading)
          const ListShimmerLoader(shrinkWrap: true)
        else if (detail.hasError)
          ErrorStateView(message: '${detail.error}', onRetry: () => ref.invalidate(diagnosticOrderDetailProvider(orderId)))
        else
          const EmptyStateView(title: 'Order not found', icon: Icons.search_off),
      ]);
    }
    final items = _orderItems(order);
    final centre = _map(order['diagnostic_centre']);
    final home = _text(order['collection_type']) == 'home_collection';
    final centreAddress = _text(centre?['address']);
    final collectionAddress = home ? _text(order['collection_address']) : centreAddress;
    final slot = _text(order['collection_time'] ?? order['time_slot']);
    final online = _text(order['payment_mode']).toLowerCase() == 'online';
    final paid = _text(order['payment_status']).toLowerCase() == 'paid';
    final itemsTotal = items.fold<double>(0, (sum, i) => sum + _money(i['subtotal'] ?? i['lab_price'] ?? i['price']));
    final service = order['service_subtotal'] != null ? _money(order['service_subtotal']) : itemsTotal;
    final fee = order['medislash_platform_fee_inr'] != null ? _money(order['medislash_platform_fee_inr']) : _money(order['platform_fee'] ?? (online ? order['total_amount'] : 0));
    final otp = _text(order['collection_otp']);
    final status = _text(order['status']).toLowerCase();
    final stage = _stages.indexOf(status.isEmpty ? 'pending' : status);
    final stopped = status == 'cancelled' || status == 'rejected';
    final reports = _maps(order['reports']);
    final reportReady = reports.isNotEmpty || stage >= 4;
    final patient = _map(order['patient']);
    final patientName = _text(order['patient_name']).isNotEmpty ? _text(order['patient_name']) : '${patient?['f_name'] ?? ''} ${patient?['l_name'] ?? ''}'.trim();
    final patientPhone = _text(order['patient_phone'] ?? patient?['phone']);
    final config = ref.watch(appConfigProvider).valueOrNull;
    final support = configValue(config, 'medislash_phone', configValue(config, 'phone'));
    final collection = _day(order['collection_date'], 'EEE, d MMM');

    final steps = <({String title, String subtitle, bool done, IconData icon, VoidCallback? onTap})>[
      (title: 'Order placed', subtitle: _day(order['created_at']), done: true, icon: Icons.receipt_long_outlined, onTap: null),
      if (stopped)
        (title: orderStatus(order).label, subtitle: _text(order['cancellation_reason'] ?? order['rejected_reason']), done: false, icon: Icons.cancel_outlined, onTap: null)
      else ...[
        (title: 'Accepted by the lab', subtitle: stage >= 1 ? '' : 'Waiting', done: stage >= 1, icon: Icons.verified_outlined, onTap: null),
        if (_text(order['collection_type']) == 'home_collection')
          (
            title: 'Collector assigned',
            subtitle: _text(order['collector_name']).isEmpty ? 'Waiting' : [_text(order['collector_name']), _text(order['collector_phone'])].where((v) => v.isNotEmpty).join(' · '),
            done: _text(order['collector_name']).isNotEmpty,
            icon: Icons.person_pin_circle_outlined,
            onTap: _text(order['collector_phone']).isEmpty ? null : () => launchUrl(Uri.parse('tel:${_text(order['collector_phone']).replaceAll(' ', '')}')),
          ),
        (title: 'Sample collection', subtitle: stage >= 2 && _text(order['sample_collected_at']).isNotEmpty ? _day(order['sample_collected_at']) : _day(order['collection_date']), done: stage >= 2, icon: AppIcons.clock, onTap: null),
        (
          title: 'Report ready',
          subtitle: reportReady ? (reports.isEmpty ? _day(order['report_uploaded_at']) : 'View report') : 'Waiting',
          done: reportReady,
          icon: Icons.description_outlined,
          onTap: reportReady ? () => context.push('/diagnostics/orders/$orderId/report') : null,
        ),
      ],
    ];

    return DsScreen(
      title: 'Order',
      onRefresh: () async => ref.invalidate(diagnosticOrderDetailProvider(orderId)),
      children: [
        DsSummary([
          ('Order', _orderNumber(order, orderId)),
          if (collection.isNotEmpty) ('Collection', collection),
          ('Total', inr(service + fee)),
        ]),
        if (otp.isNotEmpty && !stopped) ...[const SizedBox(height: 10), CopyCode(otp)],
        const PartTitle('Progress', size: 18),
        for (final (i, s) in steps.indexed)
          DsListRow(
            leading: s.done
                ? SizedBox(width: 46, height: 46, child: Icon(Icons.check_rounded, size: 21, color: AppColors.textPrimary))
                : QuietTile(s.icon, muted: true),
            title: s.title,
            subtitle: s.subtitle.isEmpty ? null : s.subtitle,
            divider: i < steps.length - 1 || true,
            onTap: s.onTap,
          ),
        const DsLabel('Tests in this order'),
        if (items.isEmpty)
          Text('No test items found', style: TextStyle(color: AppColors.textMuted))
        else
          DsGroup(children: [
            for (final (i, item) in items.indexed)
              DsRow(
                icon: Icons.science_outlined,
                tone: i.isOdd ? DsTone.green : DsTone.blue,
                title: _itemName(item),
                subtitle: _text(item['test_status']).isEmpty || _text(item['test_status']) == 'pending' ? null : _text(item['test_status']).replaceAll('_', ' '),
                trailing: RowValue(inr(_itemPrice(item))),
              ),
          ]),
        const DsLabel('Collection'),
        DsGroup(children: [
          DsRow(
            icon: home ? AppIcons.home : AppIcons.hospital,
            title: home ? (collectionAddress.isEmpty ? 'Home collection' : collectionAddress) : (_labName(order).isEmpty ? 'Lab visit' : _labName(order)),
            subtitle: [home ? 'Home collection' : 'Lab visit', [collection, slot].where((e) => e.isNotEmpty).join(' ')].where((e) => e.isNotEmpty).join(' · '),
          ),
          if (patientName.isNotEmpty) DsRow(icon: AppIcons.profile, tone: DsTone.green, title: patientName, subtitle: patientPhone.isEmpty ? null : patientPhone),
          if (home && _labName(order).isNotEmpty) DsRow(icon: AppIcons.hospital, title: _labName(order), subtitle: centreAddress.isEmpty ? null : centreAddress),
          if (centre != null || collectionAddress.isNotEmpty)
            DsRow(icon: Icons.directions_outlined, tone: DsTone.green, title: 'Get directions', subtitle: 'To the lab', onTap: () => _directions(centre, centreAddress)),
        ]),
        const DsLabel('Payment'),
        DsSummary([
          ('Tests, due at the lab', inr(service)),
          ('Platform fee', inr(fee)),
          ('Payment mode', online ? 'Online + pay at lab' : 'Pay at lab'),
          ('Platform fee status', paid ? 'Paid' : 'Pending'),
        ]),
        const SizedBox(height: 10),
        DsGroup(children: [
          DsRow(icon: Icons.receipt_long_outlined, title: 'Invoice', onTap: () => context.push('/diagnostics/invoice/$orderId')),
          if (labTakesVisitBookings(centre))
            DsRow(icon: AppIcons.calendar, tone: DsTone.green, title: 'Schedule lab visit', onTap: () => context.push('${RoutePaths.diagnosticsBookAppointment}?orderId=$orderId')),
        ]),
        const DsLabel('Need help?'),
        DsGroup(children: [
          if (support.isNotEmpty) DsRow(icon: AppIcons.phone, title: 'Call MediSlash', subtitle: support, onTap: () => launchUrl(Uri(scheme: 'tel', path: support.replaceAll(RegExp(r'[^0-9+]'), '')))),
          DsRow(icon: AppIcons.help, tone: DsTone.green, title: 'Questions and answers', subtitle: 'How visits and payments work', onTap: () => context.push(RoutePaths.faq)),
        ]),
      ],
    );
  }
}

/// Report of a lab order.
final class DiagnosticReportScreen extends ConsumerWidget {
  const DiagnosticReportScreen({super.key, required this.orderId});
  final String orderId;

  Future<void> _open(Map<String, dynamic> report) async {
    final url = resolveMediaUrl(_text(report['file_path']));
    if (url.isEmpty) return;
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(authStateProvider).isLoggedIn) {
      return _loginGate(context, title: 'Report', message: 'Login to view your report', onLogin: () => context.push(RoutePaths.login));
    }
    final detail = ref.watch(diagnosticOrderDetailProvider(orderId));
    final order = detail.valueOrNull;
    final reports = order == null ? const <Map<String, dynamic>>[] : _maps(order['reports']);
    if (order == null || reports.isEmpty) {
      return DsScreen(title: 'Report', children: [
        if (detail.isLoading)
          const ListShimmerLoader(shrinkWrap: true)
        else if (detail.hasError)
          ErrorStateView(message: '${detail.error}', onRetry: () => ref.invalidate(diagnosticOrderDetailProvider(orderId)))
        else
          DsMessage(icon: Icons.hourglass_empty_rounded, title: 'No report yet', message: 'It appears here once the lab uploads it.', child: DsButton('Back to order', onPressed: () => context.go('/diagnostics/orders/$orderId'))),
      ]);
    }
    final first = reports.first;
    final path = _text(first['file_path']);
    final image = RegExp(r'\.(jpe?g|png|webp)(\?|$)', caseSensitive: false).hasMatch(path);
    final patient = _map(order['patient']);
    final patientName = _text(order['patient_name']).isNotEmpty ? _text(order['patient_name']) : '${patient?['f_name'] ?? ''} ${patient?['l_name'] ?? ''}'.trim();
    final collected = _day(order['sample_collected_at']);
    return DsScreen(
      title: 'Report',
      onRefresh: () async => ref.invalidate(diagnosticOrderDetailProvider(orderId)),
      children: [
        DsCard(
          radius: 20,
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_orderName(order), style: TextStyle(color: AppColors.textPrimary, fontSize: 15, fontWeight: FontWeight.w700)),
            Text([_labBrand(order), _day(first['uploaded_at'])].where((e) => e.isNotEmpty).join(' · '), style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
          ]),
        ),
        const SizedBox(height: 12),
        Semantics(
          button: true,
          label: 'Open the report',
          child: DsCard(
            radius: 20,
            onTap: () => _open(first),
            child: SizedBox(
              height: 258,
              width: double.infinity,
              child: image
                  ? Image.network(resolveMediaUrl(path), fit: BoxFit.cover, alignment: Alignment.topCenter, errorBuilder: (_, _, _) => const _PaperLines())
                  : const _PaperLines(),
            ),
          ),
        ),
        const SizedBox(height: 12),
        DsGroup(children: [
          for (final (i, r) in reports.indexed)
            DsRow(
              icon: Icons.file_download_outlined,
              title: reports.length == 1 ? 'Download ${_text(r['file_type']).toUpperCase().isEmpty ? 'file' : _text(r['file_type']).toUpperCase()}' : 'Download report ${i + 1}',
              subtitle: reports.length == 1 ? null : _text(r['file_name']),
              onTap: () => _open(r),
            ),
          DsRow(icon: AppIcons.doctor, tone: DsTone.green, title: 'Show to a doctor', onTap: () => context.push(RoutePaths.askSpecialist)),
          DsRow(icon: Icons.receipt_long_outlined, title: 'Invoice', onTap: () => context.push('/diagnostics/invoice/$orderId')),
        ]),
        const DsLabel('In this report'),
        DsGroup(children: [
          for (final item in _orderItems(order)) DsRow(icon: Icons.science_outlined, title: _itemName(item)),
          if (patientName.isNotEmpty) DsRow(icon: AppIcons.profile, tone: DsTone.green, title: patientName, subtitle: collected.isEmpty ? null : 'Collected $collected'),
          if (_labName(order).isNotEmpty) DsRow(icon: AppIcons.hospital, title: _labBrand(order), subtitle: _labBranch(order).isEmpty ? null : _labBranch(order)),
        ]),
        const DsFootnote('Ask a doctor to explain your results.'),
      ],
    );
  }
}

final class _PaperLines extends StatelessWidget {
  const _PaperLines();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 24, 18, 18),
        child: LayoutBuilder(
          builder: (context, box) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final f in const [1.0, 0.58, 1.0, 1.0, 0.58, 1.0])
              Container(width: box.maxWidth * f, height: 9, margin: const EdgeInsets.only(bottom: 14), decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(5))),
            const Spacer(),
            Center(child: Text('Tap to open', style: TextStyle(color: AppColors.textMuted, fontSize: 12))),
          ]),
        ),
      );
}

final class DiagnosticAppointmentDetailScreen extends ConsumerWidget {
  const DiagnosticAppointmentDetailScreen({super.key, required this.appointmentId});
  final String appointmentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(diagnosticAppointmentDetailProvider(appointmentId));
    final appt = detail.valueOrNull;
    final otp = _text(appt?['collection_otp']);
    final date = _day(appt?['appointment_date'] ?? appt?['date'], 'EEE, d MMM yyyy');
    final time = _text(appt?['time_slot'] ?? appt?['time']);
    return DsScreen(
      title: 'Lab visit',
      onRefresh: () async => ref.invalidate(diagnosticAppointmentDetailProvider(appointmentId)),
      children: [
        if (appt == null && detail.isLoading) const ListShimmerLoader(shrinkWrap: true),
        if (detail.hasError) ErrorStateView(message: '${detail.error}', onRetry: () => ref.invalidate(diagnosticAppointmentDetailProvider(appointmentId))),
        if (appt != null) ...[
          DsSummary([
            if (_text(appt['booking_reference']).isNotEmpty) ('Reference', _text(appt['booking_reference'])),
            if (date.isNotEmpty) ('Date', date),
            if (time.isNotEmpty) ('Time', time),
            if (_text(appt['status']).isNotEmpty) ('Status', _text(appt['status'])),
          ]),
          if (otp.isNotEmpty) ...[const SizedBox(height: 10), CopyCode(otp)],
          if (appt['diagnostic_order_id'] != null) ...[
            const SizedBox(height: 10),
            DsGroup(children: [
              DsRow(icon: Icons.receipt_long_outlined, title: 'Order #${appt['diagnostic_order_id']}', onTap: () => context.push('/diagnostics/orders/${appt['diagnostic_order_id']}')),
            ]),
          ],
        ],
      ],
    );
  }
}
