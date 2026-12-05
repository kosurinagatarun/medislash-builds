import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:medislashapk/core/config/app_config.dart';

const _defaultFee = 20.0;

const _idAppointmentFee = 'medislash_platform_fee_appointment_inr';
const _idDiagnosticsFee = 'medislash_platform_fee_diagnostics_inr';

double _parseFee(String? raw) {
  final value = double.tryParse('${raw ?? ''}'.trim());
  if (value == null || value < 0) return _defaultFee;
  return value > 1e6 ? 1e6 : value;
}

final appointmentPlatformFeeProvider = Provider<double>((ref) {
  final config = ref.watch(appConfigProvider).valueOrNull;
  return _parseFee(configValue(config, _idAppointmentFee));
});

final diagnosticsPlatformFeeProvider = Provider<double>((ref) {
  final config = ref.watch(appConfigProvider).valueOrNull;
  return _parseFee(configValue(config, _idDiagnosticsFee));
});
