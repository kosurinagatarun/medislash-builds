import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/cart/cart_providers.dart';

/// A coupon link (medislash:///coupon/CODE) that was opened: the next lab checkout tries it.
abstract final class PendingLabCoupon {
  static String? code;
}

/// What the server worked out for a lab coupon: the app only shows these numbers and sends the code back.
final class LabCouponQuote {
  const LabCouponQuote({
    required this.code,
    required this.percent,
    required this.discount,
    required this.payable,
    this.providerDiscount = 0,
    this.payAtLab,
    this.appliesOn = 'platform_fee',
  });

  final String code;
  final double percent;

  /// Rupees taken off the platform fee paid online.
  final double discount;

  /// What is paid online after the discount.
  final double payable;

  /// Rupees taken off the lab's own price, paid at the lab (full-bill coupons).
  final double providerDiscount;

  /// What is left to pay at the lab, when the server knew the bill.
  final double? payAtLab;
  final String appliesOn;

  double get total => discount + providerDiscount;

  String get summary => '$code applied · ${percent == percent.roundToDouble() ? percent.round() : percent}% off';
}

/// One coupon in the offers list.
final class LabOffer {
  const LabOffer({
    required this.code,
    required this.description,
    required this.percent,
    required this.appliesOn,
    required this.eligible,
    required this.reason,
    required this.discountTotal,
    required this.onlineDiscount,
    required this.providerDiscount,
    required this.payableOnline,
    required this.payAtLab,
    required this.best,
    required this.targeted,
    required this.endsOn,
  });

  final String code;
  final String description;
  final double percent;
  final String appliesOn;
  final bool eligible;

  /// Why a locked offer cannot be used yet ("Add tests worth ₹200 more to unlock.").
  final String? reason;
  final double discountTotal;
  final double onlineDiscount;
  final double providerDiscount;
  final double payableOnline;
  final double payAtLab;
  final bool best;
  final bool targeted;
  final String? endsOn;

  LabCouponQuote toQuote() => LabCouponQuote(
        code: code,
        percent: percent,
        discount: onlineDiscount,
        payable: payableOnline,
        providerDiscount: providerDiscount,
        payAtLab: payAtLab,
        appliesOn: appliesOn,
      );
}

final class ReferralInfo {
  const ReferralInfo({required this.code, required this.friendPercent, required this.rewardPercent});

  final String code;
  final double friendPercent;
  final double rewardPercent;
}

final class LabOffers {
  const LabOffers({this.offers = const [], this.bestCode, this.referral, this.visitEnabled = false});

  /// Whether the server accepts coupons on lab visit bookings yet.
  final bool visitEnabled;

  final List<LabOffer> offers;
  final String? bestCode;
  final ReferralInfo? referral;

  Iterable<LabOffer> get usable => offers.where((o) => o.eligible);
  LabOffer? get best => offers.where((o) => o.best && o.eligible).firstOrNull;
}

/// ₹12 or ₹12.50: paise only when there are some, so the amount shown is the amount charged.
String rupees(num v) {
  final whole = v.roundToDouble() == v.toDouble();
  return '₹${whole ? v.round() : v.toStringAsFixed(2)}';
}

double _d(dynamic v) => double.tryParse('$v') ?? 0;

/// Reads the answer of `lab-coupons/offers`.
LabOffers readLabOffers(Map<String, dynamic>? body) {
  final data = body?['data'];
  if (body == null || body['status'] != true || data is! Map) return const LabOffers();
  final list = data['offers'];
  final ref = data['referral'];
  return LabOffers(
    offers: [
      if (list is List)
        for (final o in list)
          if (o is Map)
            LabOffer(
              code: '${o['code'] ?? ''}',
              description: '${o['description'] ?? ''}',
              percent: _d(o['percent']),
              appliesOn: '${o['applies_on'] ?? 'platform_fee'}',
              eligible: o['eligible'] == true,
              reason: o['reason']?.toString(),
              discountTotal: _d(o['discount_total']),
              onlineDiscount: _d(o['online_discount']),
              providerDiscount: _d(o['provider_discount']),
              payableOnline: _d(o['payable_online']),
              payAtLab: _d(o['pay_at_lab']),
              best: o['best'] == true,
              targeted: o['targeted'] == true,
              endsOn: o['ends_on']?.toString(),
            ),
    ],
    visitEnabled: data['visit_enabled'] == true,
    bestCode: data['best_code']?.toString(),
    referral: ref is Map ? ReferralInfo(code: '${ref['code']}', friendPercent: _d(ref['friend_percent']), rewardPercent: _d(ref['reward_percent'])) : null,
  );
}

/// Tells the server this booking comes from the app, so app-only and website-only coupons are told apart.
Map<String, String> bookingChannel() {
  final ios = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  // The order API only accepts these exact names for "source".
  return {'source': kIsWeb ? 'Web' : (ios ? 'Ios App' : 'Android App'), 'platform': kIsWeb ? 'web' : (ios ? 'ios' : 'android')};
}

/// The cart as the server wants it for coupons: ids only, prices are looked up there.
/// [patients] is how many family members the tests are booked for: the order repeats the cart for each of them.
List<Map<String, dynamic>> labCouponItems(List<CartItem> cart, {int patients = 1}) => [
      for (final e in cart)
        if (e.extra['is_package'] == true)
          {'package_id': e.extra['package_id'] ?? e.id, 'quantity': e.quantity * patients}
        else
          {'test_id': e.extra['test_id'] ?? e.id, 'quantity': e.quantity * patients},
    ];

/// Reads the answer of `lab-coupons/validate`; [message] is shown to the patient either way.
({LabCouponQuote? value, String message}) readLabCouponAnswer(Map<String, dynamic>? body) {
  if (body == null) return (value: null, message: 'Could not check this coupon. Try again.');
  final data = body['data'];
  if (body['status'] == true && data is Map) {
    final payable = double.tryParse('${data['payable']}');
    final discount = double.tryParse('${data['discount']}');
    final provider = _d(data['provider_discount']);
    final code = '${data['code'] ?? ''}'.trim();
    if (payable != null && discount != null && discount + provider > 0 && code.isNotEmpty) {
      return (
        value: LabCouponQuote(
          code: code,
          percent: _d(data['percent']),
          discount: discount,
          payable: payable,
          providerDiscount: provider,
          payAtLab: double.tryParse('${data['pay_at_lab']}'),
          appliesOn: '${data['applies_on'] ?? 'platform_fee'}',
        ),
        message: 'Coupon applied',
      );
    }
  }
  final msg = '${body['message'] ?? body['msg'] ?? ''}'.trim();
  return (value: null, message: msg.isEmpty ? 'This coupon is not valid.' : msg);
}

Future<({LabCouponQuote? value, String message})> checkLabCoupon(
  WidgetRef ref, {
  required String code,
  required String centreId,
  List<CartItem> cart = const [],
  String collectionType = 'lab_visit',
  int patients = 1,
  String kind = 'order',
}) async {
  try {
    final res = await ref.read(apiClientProvider).post(
      'lab-coupons/validate',
      data: {
        'code': code.trim(),
        'diagnostic_centre_id': centreId,
        'kind': kind,
        'collection_type': collectionType,
        if (cart.isNotEmpty) 'items': labCouponItems(cart, patients: patients),
        ...bookingChannel(),
      },
    );
    return readLabCouponAnswer(res.raw);
  } catch (_) {
    return (value: null, message: 'Could not check this coupon. Check your connection and try again.');
  }
}

/// Every coupon this patient can see for this cart: usable ones with the saving, locked ones with the reason.
Future<LabOffers> fetchLabOffers(WidgetRef ref, {required String centreId, required List<CartItem> cart, String collectionType = 'lab_visit', int patients = 1, String kind = 'order'}) async {
  try {
    final res = await ref.read(apiClientProvider).post(
      'lab-coupons/offers',
      data: {'diagnostic_centre_id': centreId, 'kind': kind, 'collection_type': collectionType, 'items': labCouponItems(cart, patients: patients), ...bookingChannel()},
    );
    return readLabOffers(res.raw);
  } catch (_) {
    return const LabOffers();
  }
}
