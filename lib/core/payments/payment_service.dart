import 'dart:async';
import 'dart:convert';

import 'package:flutter_cashfree_pg_sdk/api/cferrorresponse/cferrorresponse.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpayment/cfwebcheckoutpayment.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpaymentgateway/cfpaymentgatewayservice.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfsession/cfsession.dart';
import 'package:flutter_cashfree_pg_sdk/utils/cfenums.dart';
import 'package:flutter_cashfree_pg_sdk/utils/cfexceptions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/api/api_response.dart';
import 'package:medislashapk/core/payments/after_payment.dart';

final paymentGatewaysProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final res = await ref.read(apiClientProvider).get(ApiEndpoints.paymentGateways);
  return res.listData.where((g) {
    final title = g['title']?.toString().toLowerCase() ?? '';
    return title.contains('cashfree');
  }).toList();
});

/// Always prefer Cashfree for online checkout (normalized key).
String preferredPaymentGatewayKey([List<Map<String, dynamic>>? gateways]) {
  if (gateways == null || gateways.isEmpty) return 'cashfree';
  for (final g in gateways) {
    final title = g['title']?.toString().toLowerCase() ?? '';
    if (title.contains('cashfree')) return 'cashfree';
  }
  final first = gateways.first['title']?.toString().toLowerCase().trim() ?? '';
  return first.isEmpty ? 'cashfree' : first;
}

String paymentGatewayKey(Map<String, dynamic> gateway) {
  final title = gateway['title']?.toString().toLowerCase() ?? '';
  if (title.contains('cashfree')) return 'cashfree';
  return title.isEmpty ? 'cashfree' : title;
}

final cashfreePaymentServiceProvider = Provider<CashfreePaymentService>((ref) {
  return CashfreePaymentService(ref);
});

/// User-facing message for Cashfree SDK / integrity failures.
String cashfreePaymentErrorMessage(String? raw) {
  final message = raw?.trim() ?? '';
  if (message.isEmpty) return 'Payment failed or was cancelled';
  final lower = message.toLowerCase();
  if (lower.contains('installer_package_not_approved') ||
      lower.contains('not a trusted source') ||
      lower.contains('installed from play store')) {
    return 'Online payment is blocked on sideloaded/debug installs. '
        'Use Pay at hospital to test booking, install from Play Store internal testing, '
        'or ask admin to enable Cashfree sandbox for dev API.';
  }
  if (lower.contains('whitelist') || lower.contains('not enabled or approved')) {
    return 'This app package is not whitelisted in Cashfree yet. '
        'Ask admin to whitelist in.medislash.app on the Cashfree merchant dashboard.';
  }
  return message;
}

final class PaymentResult {
  const PaymentResult({required this.paymentTransactionId, this.cfOrderId});
  final String paymentTransactionId;
  final String? cfOrderId;
}

final class CashfreePaymentService {
  CashfreePaymentService(this._ref) {
    _gateway.setCallback(_onVerify, _onError);
  }

  final Ref _ref;
  final _gateway = CFPaymentGatewayService();
  Completer<PaymentResult>? _active;

  Future<PaymentResult> pay({
    required double amountInr,
    required String paymentType,
    required Map<String, dynamic> payload,
  }) async {
    if (_active != null && !_active!.isCompleted) {
      throw ApiException('A payment is already in progress');
    }

    final createRes = await _ref.read(apiClientProvider).post(
          ApiEndpoints.createCfOrder,
          auth: true,
          data: {
            'amount': amountInr,
            'type': paymentType,
            'payload': jsonEncode(payload),
            if (kDebugMode) 'environment': 'sandbox',
          },
        );

    if (!createRes.status) {
      throw ApiException(createRes.message ?? 'Failed to create payment order');
    }

    final body = createRes.mapData ?? {};
    final paymentSessionId = body['payment_session_id']?.toString() ??
        (createRes.data is Map
            ? (createRes.data as Map)['payment_session_id']?.toString()
            : null);
    final cfOrderId = body['cf_order_id']?.toString() ??
        (createRes.data is Map ? (createRes.data as Map)['cf_order_id']?.toString() : null);
    final environmentRaw = body['environment']?.toString() ?? 'sandbox';
    var environment =
        environmentRaw.toLowerCase() == 'production' ? CFEnvironment.PRODUCTION : CFEnvironment.SANDBOX;
    if (kDebugMode && environment == CFEnvironment.PRODUCTION) {
      debugPrint(
        'Cashfree: server returned production in a debug build. '
        'Sideloaded installs cannot pay in production — use Pay at hospital, Play Store internal testing, or sandbox API keys.',
      );
    }

    if (paymentSessionId == null || cfOrderId == null) {
      throw ApiException('Payment session was not returned by the server');
    }

    final completer = Completer<PaymentResult>();
    _active = completer;

    try {
      final session = CFSessionBuilder()
          .setEnvironment(environment)
          .setOrderId(cfOrderId)
          .setPaymentSessionId(paymentSessionId)
          .build();
      final checkout = CFWebCheckoutPaymentBuilder().setSession(session).build();
      _gateway.doPayment(checkout);
    } on CFException catch (e) {
      _active = null;
      throw ApiException(e.message);
    }

    return completer.future.timeout(
      const Duration(minutes: 10),
      onTimeout: () {
        _active = null;
        throw ApiException('Payment timed out');
      },
    );
  }

  Future<void> _onVerify(String orderId) async {
    try {
      final paymentId = await _resolvePaymentId(orderId);
      _active?.complete(PaymentResult(paymentTransactionId: paymentId, cfOrderId: orderId));
    } catch (e) {
      _active?.completeError(e);
    } finally {
      _active = null;
    }
  }

  void _onError(CFErrorResponse errorResponse, String orderId) {
    final message = cashfreePaymentErrorMessage(errorResponse.getMessage());
    _active?.completeError(ApiException(message));
    _active = null;
    if (kDebugMode) {
      debugPrint('Cashfree error for $orderId: ${errorResponse.getMessage() ?? message}');
    }
  }

  Future<String> _resolvePaymentId(String orderId) async {
    String? paymentIdIn(ApiResponse res) =>
        res.mapData?['payment_id']?.toString() ?? (res.data is Map ? (res.data as Map)['payment_id']?.toString() : null);
    var notPaid = false;
    try {
      final res = await retryAfterPayment<ApiResponse>(
        () => _ref.read(apiClientProvider).get(
              '${ApiEndpoints.verifyCfPayment}?order_id=${Uri.encodeComponent(orderId)}',
              auth: true,
            ),
        done: (res) => paymentIdIn(res)?.isNotEmpty ?? false,
        attempts: 12,
        wait: (attempt) => Duration(milliseconds: attempt <= 4 ? 750 : 1200),
      );
      final paymentId = paymentIdIn(res);
      if (paymentId != null && paymentId.isNotEmpty) return paymentId;
      notPaid = res.mapData?['payment_status'] == 'FAILED';
    } on SessionExpiredException {
      rethrow;
    } catch (_) {
      // Never answered: same as not confirmed.
    }
    // The gateway is sure nothing was taken: an ordinary failure, so the cart stays for another try.
    if (notPaid) throw ApiException('Payment failed or was cancelled');
    throw PaymentUnconfirmedException(orderId);
  }
}

Future<ApiResponse> bookAppointmentAfterPayment(
  WidgetRef ref,
  Map<String, dynamic> appointmentDetails,
) {
  return retryAfterPayment<ApiResponse>(
    () => ref.read(apiClientProvider).post(
          ApiEndpoints.addAppointment,
          auth: true,
          data: appointmentDetails,
        ),
    done: (res) => res.status || res.response == 200,
  );
}

Future<void> reportFailedBooking(
  WidgetRef ref, {
  required String failureType,
  required String failureStage,
  required String errorMessage,
  required String bookingType,
  Map<String, dynamic>? payload,
  String? paymentId,
  String? gatewayOrderId,
}) async {
  try {
    await ref.read(apiClientProvider).post(
          ApiEndpoints.reportFailedBooking,
          auth: true,
          data: {
            'failure_type': failureType,
            'failure_stage': failureStage,
            'error_message': errorMessage,
            'booking_type': bookingType,
            'payload': payload == null ? null : jsonEncode(payload),
            if (paymentId != null) 'payment_id': paymentId,
            if (gatewayOrderId != null) 'gateway_order_id': gatewayOrderId,
          },
        );
  } catch (_) {
    // Best effort only.
  }
}
