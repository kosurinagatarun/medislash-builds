import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';

/// A coupon the server accepted for one hospital: a percentage off the consultation fee.
final class AppliedCoupon {
  const AppliedCoupon({required this.id, required this.title, required this.percent, this.appliesOn = 'consultation'});

  final int id;
  final String title;
  final double percent;

  /// 'consultation': percent off the doctor's fee (paid at the hospital). 'platform_fee': percent off the fee paid online.
  final String appliesOn;

  bool get onPlatformFee => appliesOn == 'platform_fee';
}

/// Rupees off the platform fee for a platform-fee coupon, the same arithmetic the server uses (at least ₹1 stays to pay).
double couponFeeOff(double fee, AppliedCoupon? coupon) {
  if (coupon == null || !coupon.onPlatformFee || fee <= 1 || coupon.percent <= 0) return 0;
  final off = double.parse((fee * coupon.percent / 100).toStringAsFixed(2));
  final cap = double.parse((fee - 1).toStringAsFixed(2));
  return off > cap ? cap : off;
}

/// Rupees off [fee] for [coupon], to the paisa; 0 when there is no coupon or no published fee.
double couponOff(double fee, AppliedCoupon? coupon) {
  if (coupon == null || coupon.onPlatformFee || fee <= 0 || coupon.percent <= 0) return 0;
  return double.parse((fee * coupon.percent / 100).toStringAsFixed(2));
}

/// Same fields the website sends with a booking, so the server records the coupon.
Map<String, String> couponBookingFields(AppliedCoupon? coupon, double off) => coupon == null || off <= 0
    ? const {}
    : {
        'coupon_id': '${coupon.id}',
        'coupon_title': coupon.title,
        'coupon_value': coupon.percent == coupon.percent.roundToDouble() ? '${coupon.percent.round()}' : '${coupon.percent}',
        'coupon_off_amount': off.toStringAsFixed(2),
      };

/// Reads the server's answer to `get_validate`. [message] is shown to the patient either way.
({AppliedCoupon? coupon, String message}) readCouponAnswer(Map<String, dynamic>? body) {
  if (body == null) return (coupon: null, message: 'Could not check this coupon. Try again.');
  final data = body['data'];
  if (body['status'] == true && data is Map) {
    final id = int.tryParse('${data['id']}');
    final percent = double.tryParse('${data['value']}') ?? 0;
    if (id != null && id > 0 && percent > 0) {
      return (
        coupon: AppliedCoupon(id: id, title: '${data['title'] ?? ''}'.toUpperCase(), percent: percent, appliesOn: data['applies_on'] == 'platform_fee' ? 'platform_fee' : 'consultation'),
        message: 'Coupon applied',
      );
    }
  }
  final msg = '${body['msg'] ?? body['message'] ?? ''}'.trim();
  return (coupon: null, message: msg.isEmpty || msg == 'Available' ? 'This coupon is not valid.' : msg);
}

/// Asks the server whether [code] works for this patient at this hospital.
Future<({AppliedCoupon? coupon, String message})> checkCoupon(
  WidgetRef ref, {
  required String code,
  required String clinicId,
  required String userId,
}) async {
  try {
    final res = await ref.read(apiClientProvider).post(
      ApiEndpoints.validateCoupon,
      data: {'title': code.trim().toUpperCase(), 'clinic_id': clinicId, 'user_id': userId},
    );
    final raw = res.raw;
    return readCouponAnswer(raw);
  } catch (_) {
    return (coupon: null, message: 'Could not check this coupon. Check your connection and try again.');
  }
}
