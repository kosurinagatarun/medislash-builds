import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';

final class PaymentModes {
  const PaymentModes({
    required this.appointmentPlatformFeeOnline,
    required this.appointmentPayAtHospital,
    required this.appointmentZoomFullFeeOnline,
    required this.diagnosticsOnline,
    required this.diagnosticsPayAtLab,
  });

  final bool appointmentPlatformFeeOnline;
  final bool appointmentPayAtHospital;

  /// Zoom Video Call bills the full consultation fee online.
  final bool appointmentZoomFullFeeOnline;
  final bool diagnosticsOnline;
  final bool diagnosticsPayAtLab;

  static const defaults = PaymentModes(
    appointmentPlatformFeeOnline: true,
    appointmentPayAtHospital: true,
    appointmentZoomFullFeeOnline: true,
    diagnosticsOnline: true,
    diagnosticsPayAtLab: false,
  );
}

bool _strictBool(dynamic value, bool fallback) {
  if (value == true) return true;
  if (value == false) return false;
  if (value is String) {
    return ['true', '1', 'yes', 'on'].contains(value.trim().toLowerCase());
  }
  return fallback;
}

PaymentModes _parsePaymentModes(Map<String, dynamic>? payload) {
  if (payload == null) return PaymentModes.defaults;
  final appointment = payload['appointment'];
  final diagnostics = payload['diagnostics'];
  return PaymentModes(
    appointmentPlatformFeeOnline: appointment is Map
        ? _strictBool(appointment['platform_fee_online'], PaymentModes.defaults.appointmentPlatformFeeOnline)
        : PaymentModes.defaults.appointmentPlatformFeeOnline,
    appointmentPayAtHospital: appointment is Map
        ? _strictBool(appointment['pay_at_hospital'], PaymentModes.defaults.appointmentPayAtHospital)
        : PaymentModes.defaults.appointmentPayAtHospital,
    appointmentZoomFullFeeOnline: appointment is Map
        ? _strictBool(appointment['zoom_full_fee_online'], PaymentModes.defaults.appointmentZoomFullFeeOnline)
        : PaymentModes.defaults.appointmentZoomFullFeeOnline,
    diagnosticsOnline: diagnostics is Map
        ? _strictBool(diagnostics['online'], PaymentModes.defaults.diagnosticsOnline)
        : PaymentModes.defaults.diagnosticsOnline,
    diagnosticsPayAtLab: diagnostics is Map
        ? _strictBool(diagnostics['pay_at_lab'], PaymentModes.defaults.diagnosticsPayAtLab)
        : PaymentModes.defaults.diagnosticsPayAtLab,
  );
}

final paymentModesProvider = FutureProvider<PaymentModes>((ref) async {
  try {
    final res = await ref.read(apiClientProvider).get(ApiEndpoints.paymentModes);
    if (res.response == 200 && res.mapData != null) {
      return _parsePaymentModes(res.mapData);
    }
    if (res.data is Map<String, dynamic>) {
      return _parsePaymentModes(res.data as Map<String, dynamic>);
    }
  } catch (_) {}
  return PaymentModes.defaults;
});
