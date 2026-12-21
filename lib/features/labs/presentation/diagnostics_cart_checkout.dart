import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/cart/cart_providers.dart';
import 'package:medislashapk/core/config/platform_fee.dart';
import 'package:medislashapk/core/api/api_response.dart';
import 'package:medislashapk/core/payments/after_payment.dart';
import 'package:medislashapk/core/payments/payment_service.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_icons.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/labs/data/lab_coupon.dart';
import 'package:medislashapk/features/labs/presentation/lab_offers_sheet.dart';
import 'package:medislashapk/shared/widgets/design/coupon_box.dart';
import 'package:medislashapk/features/account/presentation/account_screens.dart';
import 'package:medislashapk/features/auth/presentation/login_dialog.dart';
import 'package:medislashapk/features/labs/data/diagnostic_centre_pricing.dart';
import 'package:medislashapk/features/labs/data/lab_catalog_logic.dart';
import 'package:medislashapk/features/labs/data/lab_offerings_logic.dart';
import 'package:medislashapk/features/labs/presentation/lab_widgets.dart';
import 'package:medislashapk/features/labs/presentation/labs_screens.dart' show diagnosticCentreDetailProvider;
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/shared/widgets/family_member_booking_picker.dart';

/// Website-style diagnostics cart.
final class DiagnosticsCartScreen extends ConsumerStatefulWidget {
  const DiagnosticsCartScreen({super.key});

  @override
  ConsumerState<DiagnosticsCartScreen> createState() => _DiagnosticsCartScreenState();
}

final class _DiagnosticsCartScreenState extends ConsumerState<DiagnosticsCartScreen> {
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncPrices());
  }

  Future<void> _syncPrices() async {
    final cart = ref.read(diagnosticsCartProvider);
    if (cart.isEmpty) return;
    final centreId = diagnosticsCartCentreId(cart);
    if (centreId.isEmpty) return;
    setState(() => _syncing = true);
    try {
      final catalogues = await fetchCentreCataloguesForSync(
        ref.read(apiClientProvider),
        centreId,
      );
      final next = <CartItem>[];
      for (final item in cart) {
        final isPkg = item.extra['is_package'] == true;
        if (isPkg) {
          final pkgId = item.extra['package_id'] ?? item.id;
          Map<String, dynamic>? row;
          for (final p in catalogues.packages) {
            if ('${p['package_id'] ?? p['id']}' == '$pkgId') {
              row = p;
              break;
            }
          }
          if (row == null) {
            next.add(item);
            continue;
          }
          final pp = getCentrePackagePatientPrices(row);
          final dm = getCentrePackageDiscountDisplayMeta(row);
          next.add(CartItem(
            id: item.id,
            name: item.name,
            price: pp.labVisit,
            quantity: item.quantity,
            centreId: item.centreId,
            extra: {
              ...item.extra,
              'lab_price': pp.labVisit,
              'home_collection_price': pp.homeCollection,
              'strike_lab_price': dm.strikeListLabVisit,
              'strike_home_price': dm.strikeListHome,
              'discount_badge_pct': dm.discountBadgePct,
            },
          ));
        } else {
          final testId = item.extra['test_id'] ?? item.id;
          Map<String, dynamic>? row;
          for (final t in catalogues.tests) {
            if ('${t['test_id'] ?? t['id']}' == '$testId') {
              row = t;
              break;
            }
          }
          if (row == null) {
            next.add(item);
            continue;
          }
          final bp = getCentreTestBookingPrices(row);
          final dm = getCentreTestDiscountDisplayMeta(row);
          next.add(CartItem(
            id: item.id,
            name: item.name,
            price: bp.labVisitPrice,
            quantity: item.quantity,
            centreId: item.centreId,
            extra: {
              ...item.extra,
              'lab_price': bp.labVisitPrice,
              'home_collection_price': bp.homeCollectionPrice,
              'strike_lab_price': dm.strikeListLabVisit,
              'strike_home_price': dm.strikeListHome,
              'discount_badge_pct': dm.discountBadgePct,
            },
          ));
        }
      }
      await ref.read(diagnosticsCartProvider.notifier).replaceAllSynced(next);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _proceed() async {
    final ok = await ensureLoggedInDialog(
      context,
      ref,
      signupRedirect: RoutePaths.diagnosticsCheckout,
    );
    if (!ok || !mounted) return;
    final cart = ref.read(diagnosticsCartProvider);
    if (cart.isEmpty) return;
    final centreId = diagnosticsCartCentreId(cart);
    var appointmentOnly = false;
    if (centreId.isNotEmpty) {
      try {
        final centre = await ref.read(diagnosticCentreDetailProvider(centreId).future);
        appointmentOnly = labVisitBookingOnly(centre);
      } catch (_) {}
    }
    if (!mounted) return;
    if (appointmentOnly) {
      context.push('${RoutePaths.diagnosticsBookAppointment}?centreId=$centreId');
    } else {
      context.push(RoutePaths.diagnosticsCheckout);
    }
  }

  void _editLine(CartItem item) => showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        showDragHandle: true,
        builder: (ctx) => Consumer(builder: (ctx, ref, _) {
          final line = ref.watch(diagnosticsCartProvider).where((e) => e.id == item.id && e.extra['is_package'] == item.extra['is_package']).firstOrNull;
          final notifier = ref.read(diagnosticsCartProvider.notifier);
          final qty = line?.quantity ?? 0;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, 12),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(niceTestName(item.name), style: TextStyle(color: AppColors.textPrimary, fontSize: 17, fontWeight: FontWeight.w700)),
                Text('${inr(item.price)} per ${item.extra['is_package'] == true ? 'package' : 'test'}', style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
                const SizedBox(height: 14),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  IconButton.filledTonal(tooltip: 'One less', onPressed: qty > 1 ? () => notifier.setQuantity(item.id, qty - 1, isPackage: item.extra['is_package'] == true) : null, icon: const Icon(Icons.remove_rounded)),
                  SizedBox(width: 64, child: Text('$qty', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textPrimary, fontSize: 20, fontWeight: FontWeight.w700))),
                  IconButton.filledTonal(tooltip: 'One more', onPressed: () => notifier.setQuantity(item.id, qty + 1, isPackage: item.extra['is_package'] == true), icon: const Icon(Icons.add_rounded)),
                ]),
                const SizedBox(height: 8),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: AppColors.error),
                  onPressed: () {
                    notifier.remove(item.id, isPackage: item.extra['is_package'] == true);
                    Navigator.pop(ctx);
                  },
                  child: const Text('Remove from cart'),
                ),
                DsButton('Done', arrow: false, onPressed: () => Navigator.pop(ctx)),
              ]),
            ),
          );
        }),
      );

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(diagnosticsCartProvider);
    final total = ref.watch(diagnosticsCartTotalProvider);
    final fee = ref.watch(diagnosticsPlatformFeeProvider);
    final centreId = diagnosticsCartCentreId(cart);
    final labName = cart.isEmpty ? '' : (diagnosticsCartLabName(cart).isEmpty ? 'Selected lab' : diagnosticsCartLabName(cart));
    final centre = centreId.isEmpty ? null : ref.watch(diagnosticCentreDetailProvider(centreId)).valueOrNull;
    final address = '${centre?['address'] ?? ''}'.replaceAll(RegExp(r'\s*\n\s*'), ' ').trim();
    final homeOk = centre != null && labHomeCollection(centre);
    void openLab() => context.push('/diagnostics/centres/$centreId');
    void back() => context.canPop() ? context.pop() : context.go(RoutePaths.diagnostics);

    if (cart.isEmpty) {
      return DsScreen(title: 'Cart', onBack: back, children: [
        DsMessage(
          art: 'art_blood',
          title: 'Your cart is empty',
          message: 'Browse labs and add tests to your cart',
          child: DsButton('Browse labs', onPressed: () => context.go(RoutePaths.diagnostics)),
        ),
      ]);
    }

    return DsScreen(
      title: 'Cart',
      onBack: back,
      bottom: DsButton('Continue', onPressed: _proceed),
      children: [
        if (_syncing) const LinearProgressIndicator(minHeight: 2),
        DsPromo(title: homeOk ? 'Collected at home or lab' : 'Sample at the lab', subtitle: 'Pick a time in the next step', art: 'art_blood'),
        const SizedBox(height: 4),
        for (final (i, item) in cart.indexed)
          Dismissible(
            key: ValueKey('${item.extra['is_package']}-${item.id}'),
            direction: DismissDirection.endToStart,
            onDismissed: (_) => ref.read(diagnosticsCartProvider.notifier).remove(item.id, isPackage: item.extra['is_package'] == true),
            background: Container(alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 12), child: Icon(Icons.delete_outline_rounded, color: AppColors.error)),
            child: DsListRow(
              leading: QuietTile(item.extra['is_package'] == true ? Icons.inventory_2_outlined : Icons.science_outlined, green: i.isOdd),
              title: niceTestName(item.name),
              subtitle: item.quantity > 1 ? '$labName · Qty ${item.quantity}' : labName,
              onTap: () => _editLine(item),
              trailing: Text(inr(item.lineTotal), style: TextStyle(color: AppColors.textPrimary, fontSize: 13.5, fontWeight: FontWeight.w700)),
            ),
          ),
        const SizedBox(height: 13),
        DsSummary(
          [('Tests, paid at the lab', inr(total)), ('Platform fee, paid online', inr(fee))],
          totalLabel: 'Total',
          total: inr(total + fee),
        ),
        const DsLabel('Selected lab'),
        DsGroup(children: [DsRow(icon: AppIcons.hospital, title: labName, subtitle: address.isEmpty ? 'View centre' : address, onTap: openLab)]),
        const SizedBox(height: 10),
        DsGroup(children: [
          DsRow(icon: Icons.add_rounded, title: 'Add more tests', subtitle: 'From $labName', onTap: openLab),
          DsRow(
            icon: Icons.delete_outline_rounded,
            title: 'Clear cart',
            subtitle: 'Start again with another lab',
            onTap: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Clear cart?'),
                  content: Text('Remove everything from $labName?'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No')),
                    FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Yes, clear')),
                  ],
                ),
              );
              if (ok == true) await ref.read(diagnosticsCartProvider.notifier).clear();
            },
          ),
        ]),
        const DsLabel('Good to know'),
        const DsChecklist([
          'One visit covers all tests in this cart',
          'The platform fee is paid online now',
          'Test charges are paid at the lab or when the sample is collected',
        ]),
      ],
    );
  }
}

/// Website-style diagnostics checkout.
final class DiagnosticsCheckoutScreen extends ConsumerStatefulWidget {
  const DiagnosticsCheckoutScreen({super.key});

  @override
  ConsumerState<DiagnosticsCheckoutScreen> createState() => _DiagnosticsCheckoutScreenState();
}

final class _DiagnosticsCheckoutScreenState extends ConsumerState<DiagnosticsCheckoutScreen> {
  bool _loading = false;

  /// Order created for a payment that did not go through.
  ({String signature, String id})? _unpaidOrder;
  int _step = 0;

  /// Lab coupon the server accepted; its discount and payable amount come from the server.
  LabCouponQuote? _coupon;

  /// Offers for this cart, fetched when the payment step opens. Null until then.
  LabOffers? _offers;
  bool _offersLoading = false;
  bool _autoApplied = false;
  String _offersFor = '';
  String? _gateway = 'cashfree';
  String _collectionType = 'lab_visit';
  DateTime _collectionDate = DateTime.now();
  String? _collectionTime;
  String? _gender;
  final _address = TextEditingController();
  final _patientName = TextEditingController();
  final _patientPhone = TextEditingController();
  final _patientEmail = TextEditingController();
  final _patientAge = TextEditingController();
  final _selectedMemberIds = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final user = ref.read(authStateProvider).user;
      if (user != null) {
        _patientName.text = user.displayName;
        _patientPhone.text = user.phone ?? '';
        _patientEmail.text = user.email ?? '';
      }
    });
  }

  @override
  void dispose() {
    _address.dispose();
    _patientName.dispose();
    _patientPhone.dispose();
    _patientEmail.dispose();
    _patientAge.dispose();
    super.dispose();
  }

  List<DateTime> get _dateOptions {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    return List.generate(14, (i) => start.add(Duration(days: i)));
  }

  void _applyMember(Map<String, dynamic> member) {
    setState(() {
      _patientName.text = familyMemberName(member);
      _patientPhone.text = member['phone']?.toString() ?? _patientPhone.text;
      final g = member['gender']?.toString().toLowerCase();
      if (g == 'male' || g == 'female' || g == 'other') _gender = g;
    });
  }

  /// Asks the server for this cart's offers, applies a coupon link that was opened, else the best offer (once).
  Future<void> _loadOffers(String centreId, List<CartItem> cart) async {
    if (centreId.isEmpty || cart.isEmpty) return;
    final patients = _selectedMemberIds.isEmpty ? 1 : _selectedMemberIds.length;
    final key = '$centreId|$_collectionType|$patients|${labCouponItems(cart)}';
    if (_offersLoading || key == _offersFor) return;
    _offersLoading = true;
    _offersFor = key;
    final offers = await fetchLabOffers(ref, centreId: centreId, cart: cart, collectionType: _collectionType, patients: patients);
    if (!mounted) return;
    LabCouponQuote? auto;
    final pending = PendingLabCoupon.code;
    if (pending != null) {
      PendingLabCoupon.code = null;
      final r = await checkLabCoupon(ref, code: pending, centreId: centreId, cart: cart, collectionType: _collectionType, patients: patients);
      if (!mounted) return;
      auto = r.value;
      _snack(auto != null ? 'Coupon ${auto.code} applied' : r.message);
    }
    setState(() {
      _offers = offers;
      _offersLoading = false;
      // The coupon on screen is re-checked when the cart or collection type changes, so it can never be stale.
      if (_coupon != null) _coupon = offers.offers.where((o) => o.eligible && o.code == _coupon!.code).firstOrNull?.toQuote();
      if (_coupon == null && !_autoApplied) {
        _autoApplied = true;
        _coupon = auto ?? offers.best?.toQuote();
      }
    });
  }

  Future<void> _placeOrder() async {
    final ok = await ensureLoggedInDialog(
      context,
      ref,
      signupRedirect: RoutePaths.diagnosticsCheckout,
    );
    if (!ok || !mounted) return;
    final user = ref.read(authStateProvider).user;
    if (user == null) return;
    final cart = ref.read(diagnosticsCartProvider);
    if (cart.isEmpty) return;
    var centreId = diagnosticsCartCentreId(cart);
    if (centreId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to determine diagnostic centre. Clear cart and add items again from the lab page.')),
      );
      return;
    }
    if (_collectionTime == null || _collectionTime!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Select a time slot')));
      return;
    }
    if (_collectionType == 'home_collection' && _address.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter collection address')));
      return;
    }
    if (_patientName.text.trim().isEmpty || _patientPhone.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter patient name and phone')));
      return;
    }
    final gateway = (_gateway != null && _gateway!.isNotEmpty) ? _gateway! : 'cashfree';
    _gateway = gateway;

    // Prefer numeric id from centre detail (API expects diagnostic_centre_id).
    try {
      final centre = await ref.read(diagnosticCentreDetailProvider(centreId).future);
      final numeric = centre['id'];
      if (numeric != null && '$numeric'.trim().isNotEmpty) {
        centreId = '$numeric'.trim();
      }
    } catch (_) {}
    if (!mounted) return;

    final platformFee = ref.read(diagnosticsPlatformFeeProvider);
    final payable = _coupon?.payable ?? platformFee;
    final dateYmd = DateFormat('yyyy-MM-dd').format(_collectionDate);
    final orderPayload = {
      'user_id': user.id,
      'diagnostic_centre_id': centreId,
      'collection_type': _collectionType,
      'collection_date': dateYmd,
      'collection_time': _collectionTime,
      if (_collectionType == 'home_collection') 'collection_address': _address.text.trim(),
      'payment_mode': 'online',
      'payment_status': 'pending',
      'status': 'pending',
      'total_amount': payable,
      'platform_fee': platformFee,
      if (_coupon != null) ...{'coupon_code': _coupon!.code, ...bookingChannel()},
      'items': cart.map((e) {
        final isPkg = e.extra['is_package'] == true;
        if (isPkg) {
          return {
            'package_id': e.extra['package_id'] ?? e.id,
            'quantity': e.quantity,
            'test_instructions': e.extra['instructions'] ?? '',
          };
        }
        return {
          'test_id': e.extra['test_id'] ?? e.id,
          'quantity': e.quantity,
          'test_instructions': e.extra['instructions'] ?? '',
        };
      }).toList(),
      'patient_name': _patientName.text.trim(),
      'patient_phone': _patientPhone.text.trim(),
      if (_patientEmail.text.trim().isNotEmpty) 'patient_email': _patientEmail.text.trim(),
      if (_patientAge.text.trim().isNotEmpty) 'patient_age': _patientAge.text.trim(),
      if (_gender != null) 'patient_gender': _gender,
      if (_selectedMemberIds.isNotEmpty) 'family_member_ids': _selectedMemberIds.toList(),
    };

    setState(() => _loading = true);
    PaymentResult? paid;
    String? orderId;
    try {
      // Paying again after a cancelled payment reuses the order made for the same details.
      final signature = jsonEncode(orderPayload);
      orderId = _unpaidOrder?.signature == signature ? _unpaidOrder!.id : null;
      if (orderId == null) {
        final createRes = await ref.read(apiClientProvider).post(
              ApiEndpoints.diagnosticOrders,
              auth: true,
              data: orderPayload,
            );
        if (!createRes.status && createRes.response != 200) {
          throw ApiException(createRes.message ?? 'Could not create order');
        }
        orderId = createRes.createdId;
        if (orderId == null || orderId.isEmpty) {
          throw ApiException(createRes.message ?? 'Order created but id missing');
        }
        _unpaidOrder = (signature: signature, id: orderId);
      }

      final payment = await ref.read(cashfreePaymentServiceProvider).pay(
            amountInr: payable,
            paymentType: 'DiagnosticsOrder',
            payload: {
              ...orderPayload,
              'id': orderId,
              // The server's payment backup looks the order up by this name.
              'order_id': orderId,
              'name': _patientName.text.trim().isNotEmpty ? _patientName.text.trim() : user.displayName,
              'desc': _coupon == null ? 'Platform fee' : 'Platform fee (coupon ${_coupon!.code})',
            },
          );

      paid = payment;
      await _markOrderPaid(orderId, payment.paymentTransactionId);
    } catch (e) {
      final unconfirmed = e is PaymentUnconfirmedException ? e.cfOrderId : null;
      await reportFailedBooking(
        ref,
        failureType: paid != null ? 'booking_after_payment' : 'payment_failed',
        failureStage: paid != null ? 'payment_status' : 'gateway',
        errorMessage: e.toString(),
        bookingType: 'DiagnosticsOrder',
        payload: {...orderPayload, if (orderId != null) 'order_id': orderId},
        paymentId: paid?.paymentTransactionId,
        gatewayOrderId: paid?.cfOrderId ?? unconfirmed,
      );
      if ((paid != null || unconfirmed != null) && orderId != null) {
        await _openUnconfirmedOrder(orderId);
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markOrderPaid(String orderId, String transactionId) async {
    final res = await retryAfterPayment<ApiResponse>(
      () => ref.read(apiClientProvider).post(
            '${ApiEndpoints.diagnosticOrders}/$orderId/payment-status',
            auth: true,
            data: {'payment_status': 'paid', 'transaction_id': transactionId},
          ),
      done: (res) => res.isSuccessful,
      attempts: 5,
    );
    if (!res.isSuccessful) throw ApiException(res.message ?? 'Payment not confirmed yet');
    _unpaidOrder = null;
    await ref.read(diagnosticsCartProvider.notifier).clear();
    if (mounted) context.go('/diagnostics/order-success/$orderId');
  }

  /// Money may have left the account: empty the cart so it is not paid twice, and show the order.
  Future<void> _openUnconfirmedOrder(String orderId) async {
    _unpaidOrder = null;
    await ref.read(diagnosticsCartProvider.notifier).clear();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('We are still confirming your payment. Please do not pay again. Check this order in a few minutes.'),
      duration: Duration(seconds: 10),
    ));
    context.go('/diagnostics/orders/$orderId');
  }

  void _snack(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _editAddress() async {
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, 16 + MediaQuery.viewInsetsOf(ctx).bottom + MediaQuery.viewPaddingOf(ctx).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Collection address', style: TextStyle(color: AppColors.textPrimary, fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          TextField(controller: _address, maxLines: 3, autofocus: true, textCapitalization: TextCapitalization.sentences, decoration: dsInput(hint: 'Flat, street, area, pincode')),
          const SizedBox(height: 12),
          DsButton('Save address', arrow: false, onPressed: () => Navigator.pop(ctx)),
        ]),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _editPatient() async {
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) => Consumer(builder: (ctx, ref, _) {
        final members = ref.watch(familyMembersProvider).valueOrNull ?? const <Map<String, dynamic>>[];
        return StatefulBuilder(builder: (ctx, set) {
          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, 20), children: [
              Text('Who is this test for?', style: TextStyle(color: AppColors.textPrimary, fontSize: 17, fontWeight: FontWeight.w700)),
              Text('Select one or more family members. The same tests will be booked for each person selected.', style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, height: 1.4)),
              const SizedBox(height: 10),
              DsGroup(children: [
                for (final m in members)
                  DsRow(
                    icon: AppIcons.profile,
                    title: familyMemberName(m),
                    subtitle: '${m['phone'] ?? ''}'.isEmpty ? null : '${m['phone']}',
                    selected: _selectedMemberIds.contains('${m['id']}'),
                    onTap: () {
                      final id = '${m['id']}';
                      if (_selectedMemberIds.contains(id)) {
                        _selectedMemberIds.remove(id);
                      } else {
                        _selectedMemberIds.add(id);
                        _applyMember(m);
                      }
                      set(() {});
                    },
                  ),
                DsRow(
                  icon: Icons.person_add_alt_1_outlined,
                  tone: DsTone.green,
                  title: 'Add family member',
                  onTap: () async {
                    await showModalBottomSheet<void>(
                      context: ctx,
                      useRootNavigator: true,
                      isScrollControlled: true,
                      showDragHandle: true,
                      builder: (inner) => Padding(
                        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(inner).bottom),
                        child: FamilyMemberBookingPicker(
                          selectedMemberId: null,
                          onSelected: (m) {
                            if (m != null) {
                              _selectedMemberIds.add('${m['id']}');
                              _applyMember(m);
                              set(() {});
                            }
                            Navigator.pop(inner);
                          },
                        ),
                      ),
                    );
                    ref.invalidate(familyMembersProvider);
                  },
                ),
              ]),
              const DsLabel('Patient details'),
              DsGroup(children: [
                DsFieldRow('Name', controller: _patientName, hint: 'Required', textCapitalization: TextCapitalization.words),
                DsFieldRow('Phone', controller: _patientPhone, hint: 'Required', keyboardType: TextInputType.phone),
                DsFieldRow('Email', controller: _patientEmail, hint: 'Optional', keyboardType: TextInputType.emailAddress),
                DsFieldRow('Age', controller: _patientAge, hint: 'Optional', keyboardType: TextInputType.number),
              ]),
              const DsLabel('Gender'),
              Wrap(spacing: 8, children: [
                for (final g in const ['male', 'female', 'other'])
                  DsChoice(label: '${g[0].toUpperCase()}${g.substring(1)}', selected: _gender == g, onTap: () => set(() => _gender = _gender == g ? null : g)),
              ]),
              const SizedBox(height: 16),
              DsButton('Done', arrow: false, onPressed: () => Navigator.pop(ctx)),
            ]),
          );
        });
      }),
    );
    if (mounted) setState(() {});
  }

  Future<void> _toCheckout() async {
    if (_collectionTime == null || _collectionTime!.isEmpty) return _snack('Select a time slot');
    if (_collectionType == 'home_collection' && _address.text.trim().isEmpty) return _editAddress();
    if (_patientName.text.trim().isEmpty || _patientPhone.text.trim().isEmpty) {
      _snack('Enter patient name and phone');
      return _editPatient();
    }
    setState(() => _step = 1);
  }

  void _setType(String type) {
    if (_collectionType != type) {
      setState(() {
        _collectionType = type;
        _collectionTime = null;
      });
    }
    if (type == 'home_collection' && _address.text.trim().isEmpty) _editAddress();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authStateProvider);
    void leave() => context.canPop() ? context.pop() : context.go(RoutePaths.diagnosticsCart);
    if (!auth.isLoggedIn) {
      return DsScreen(title: 'Checkout', onBack: leave, children: [
        DsMessage(
          icon: Icons.lock_outline_rounded,
          title: 'Sign in to checkout',
          message: 'Enter your mobile number to continue — you will stay on this screen after login.',
          child: DsButton('Login', onPressed: () async {
            final ok = await ensureLoggedInDialog(context, ref, signupRedirect: RoutePaths.diagnosticsCheckout);
            if (ok && context.mounted) setState(() {});
          }),
        ),
      ]);
    }

    final cart = ref.watch(diagnosticsCartProvider);
    if (cart.isEmpty) {
      return DsScreen(title: 'Checkout', onBack: leave, children: [
        DsMessage(art: 'art_blood', title: 'Cart is empty', child: DsButton('Browse labs', onPressed: () => context.go(RoutePaths.diagnostics))),
      ]);
    }

    final cartTotal = ref.watch(diagnosticsCartTotalProvider);
    final platformFee = ref.watch(diagnosticsPlatformFeeProvider);
    final payable = _coupon?.payable ?? platformFee;
    final gateways = ref.watch(paymentGatewaysProvider);
    final centreId = diagnosticsCartCentreId(cart);
    final labName = (cart.first.extra['labName'] ?? cart.first.extra['centre_name'] ?? 'Lab').toString();
    final centreAsync = centreId.isEmpty ? null : ref.watch(diagnosticCentreDetailProvider(centreId));
    final centre = centreAsync?.valueOrNull;
    final labPlace = centre == null ? labName : (labArea(centre).isEmpty ? labName : labArea(centre));
    final homeOk = centre != null && labHomeCollection(centre);
    final dateYmd = DateFormat('yyyy-MM-dd').format(_collectionDate);
    if (_step == 1) WidgetsBinding.instance.addPostFrameCallback((_) => _loadOffers(centreId, cart));
    final slotsAsync = centreId.isEmpty ? null : ref.watch(suggestedSlotsProvider(SuggestedSlotsQuery(centreId: centreId, dateYmd: dateYmd)));
    // Keep the family list warm for the patient sheet.
    ref.watch(familyMembersProvider);

    ref.listen(paymentGatewaysProvider, (previous, next) {
      next.whenData((items) {
        if (!mounted) return;
        final key = preferredPaymentGatewayKey(items);
        if (_gateway != key) setState(() => _gateway = key);
      });
    });

    final home = _collectionType == 'home_collection';
    final dates = DsDateStrip(
      dates: _dateOptions,
      selected: _collectionDate,
      onSelected: (d) => setState(() {
        _collectionDate = d;
        _collectionTime = null;
      }),
    );
    final times = slotsAsync == null
        ? Text('Unable to determine diagnostic centre.', style: TextStyle(color: AppColors.textMuted))
        : slotsAsync.when(
            loading: () => const LinearProgressIndicator(),
            error: (e, _) => Text('$e'),
            data: (result) => result.available.isEmpty
                ? Text('No slots left for this day. Pick another date.', style: TextStyle(color: AppColors.textMuted, fontSize: 13))
                : DaySlots(slots: result.available, selected: _collectionTime, onSelected: (s) => setState(() => _collectionTime = s)),
          );
    final patient = _patientName.text.trim().isEmpty ? auth.user!.displayName.trim() : _patientName.text.trim();
    final addressRow = DsRow(icon: AppIcons.home, title: 'Home', subtitle: _address.text.trim().isEmpty ? 'Add collection address' : _address.text.trim(), onTap: _editAddress);

    if (_step == 0) {
      return DsScreen(
        key: const ValueKey('collection-time'),
        title: 'Collection time',
        onBack: leave,
        bottom: DsButton('Continue', onPressed: _toCheckout),
        children: [
          const DsLabel('Date', top: 4),
          dates,
          const SizedBox(height: 16),
          times,
          const DsLabel('Patient'),
          DsGroup(children: [
            DsRow(
              icon: AppIcons.profile,
              title: patient.isEmpty ? 'Add patient details' : patient,
              subtitle: _selectedMemberIds.length > 1 ? '${_selectedMemberIds.length} family members selected' : null,
              onTap: _editPatient,
            ),
          ]),
          if (home) ...[const DsLabel('Address'), DsGroup(children: [addressRow])],
          const DsLabel('On the day'),
          DsChecklist([
            'Keep your phone reachable',
            home ? 'Share the collection code with the collector' : 'Show the collection code at the lab',
            "Follow the lab's instructions before the sample",
          ]),
        ],
      );
    }

    final gatewayItems = gateways.valueOrNull;
    final chosen = _gateway ?? (gatewayItems == null ? null : preferredPaymentGatewayKey(gatewayItems));
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _step = 0);
      },
      child: DsScreen(
        key: const ValueKey('checkout'),
        title: 'Checkout',
        onBack: () => setState(() => _step = 0),
        bottom: DsButton('Pay ${rupees(payable)}', kind: DsButtonKind.success, loading: _loading, onPressed: _placeOrder),
        children: [
          const PartTitle('Sample collection', top: 4, size: 18),
          _CollectionOption(
            icon: AppIcons.home,
            title: 'At home',
            subtitle: !homeOk ? 'Not available at this lab' : (_address.text.trim().isEmpty ? 'Add your address' : _address.text.trim()),
            selected: home,
            onTap: homeOk ? () => _setType('home_collection') : null,
          ),
          const SizedBox(height: 10),
          _CollectionOption(icon: AppIcons.hospital, title: 'At the lab', subtitle: labPlace, selected: !home, onTap: () => _setType('lab_visit')),
          if (home) ...[const SizedBox(height: 10), DsGroup(children: [addressRow])],
          const PartTitle('Date', size: 18),
          dates,
          const SizedBox(height: 12),
          if (_collectionTime == null) times else DsGroup(children: [DsRow(icon: AppIcons.clock, title: _collectionTime!, subtitle: 'Collection time', onTap: () => setState(() => _step = 0))]),
          const SizedBox(height: 14),
          if (centreId.isNotEmpty) ...[
            if (_coupon != null) LabSavedBanner(coupon: _coupon!),
            if ((_offers?.offers.isNotEmpty ?? false) || _offers?.referral != null)
              DsGroup(children: [
                DsRow(
                  icon: Icons.local_offer_outlined,
                  tone: DsTone.green,
                  title: 'Offers for you',
                  subtitle: (_offers!.usable.isEmpty) ? 'See what unlocks with your cart' : '${_offers!.usable.length} available · best saves ${rupees(_offers!.best?.discountTotal ?? 0)}',
                  onTap: () => showLabOffersSheet(
                    context,
                    offers: _offers!,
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
              check: (code) => checkLabCoupon(ref, code: code, centreId: '${centre?['id'] ?? centreId}', cart: cart, collectionType: _collectionType, patients: _selectedMemberIds.isEmpty ? 1 : _selectedMemberIds.length),
              enabled: !_loading,
              onChanged: (c) => setState(() {
                _coupon = c;
                _autoApplied = true;
              }),
            ),
          ],
          DsSummary(
            [
              ('Tests, paid at the lab', inr(cartTotal)),
              if (_coupon != null && _coupon!.providerDiscount > 0) ('Coupon ${_coupon!.code} off lab price', '- ${rupees(_coupon!.providerDiscount)}'),
              ('Platform fee', rupees(platformFee)),
              if (_coupon != null && _coupon!.discount > 0) ('Coupon ${_coupon!.code} off platform fee', '- ${rupees(_coupon!.discount)}'),
              if (_coupon != null && _coupon!.providerDiscount > 0 && _coupon!.payAtLab != null) ('To pay at the lab', rupees(_coupon!.payAtLab!)),
            ],
            totalLabel: 'Pay online',
            total: rupees(payable),
          ),
          const DsLabel('Patient'),
          DsGroup(children: [DsRow(icon: AppIcons.profile, title: patient.isEmpty ? 'Add patient details' : patient, subtitle: _patientPhone.text.trim(), onTap: _editPatient)]),
          const DsLabel('Tests'),
          DsGroup(children: [
            for (final (i, item) in cart.indexed)
              DsRow(
                icon: Icons.science_outlined,
                tone: i.isOdd ? DsTone.green : DsTone.blue,
                title: niceTestName(item.name),
                subtitle: item.quantity > 1 ? '$labName · Qty ${item.quantity}' : labName,
                trailing: RowValue(inr(item.lineTotal)),
              ),
          ]),
          const DsLabel('Pay with'),
          ...gateways.when(
            loading: () => const [LinearProgressIndicator()],
            error: (e, _) => [Text('$e')],
            data: (items) => [
              if (items.isEmpty)
                Text('No online payment gateway is active. Contact support.', style: TextStyle(color: AppColors.textMuted, fontSize: 13))
              else
                DsGroup(children: [
                  for (final g in items)
                    DsRow(
                      icon: Icons.account_balance_wallet_outlined,
                      title: '${g['title'] ?? 'Cashfree'}',
                      subtitle: 'UPI, cards, net banking, wallets',
                      selected: chosen == paymentGatewayKey(g) || (paymentGatewayKey(g) == 'cashfree' && (chosen?.contains('cashfree') ?? false)),
                      onTap: _loading ? null : () => setState(() => _gateway = paymentGatewayKey(g)),
                    ),
                ]),
            ],
          ),
          InkWell(onTap: () => context.push(RoutePaths.paymentPolicy), child: const DsFootnote('Refunds follow the payment policy.')),
        ],
      ),
    );
  }
}

final class _CollectionOption extends StatelessWidget {
  const _CollectionOption({required this.icon, required this.title, required this.subtitle, required this.selected, required this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        enabled: onTap != null,
        child: Opacity(
          opacity: onTap == null ? 0.55 : 1,
          child: Material(
            color: selected ? AppColors.primaryTint : AppColors.surfaceSubtle,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: selected ? AppColors.action.withValues(alpha: 0.5) : Colors.transparent, width: 1.3)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(15)),
                    child: Icon(icon, size: 21, color: AppColors.primary),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(title, style: TextStyle(color: AppColors.textPrimary, fontSize: 15.5, fontWeight: FontWeight.w700, letterSpacing: -0.25)),
                      Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
                    ]),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.surface, border: Border.all(color: selected ? AppColors.action : AppColors.disabled, width: selected ? 7 : 1.5)),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
}
