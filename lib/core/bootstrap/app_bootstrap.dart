import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:medislashapk/core/config/app_config.dart';
import 'package:medislashapk/core/location/selected_city_provider.dart';

/// Unblocks home as soon as city prefs are ready — config loads in parallel.
final appBootstrapProvider = FutureProvider<void>((ref) async {
  await ref.read(selectedCityProvider.notifier).ensureReady();
  // Warm config without blocking first home API wave.
  unawaited(ref.read(appConfigProvider.future));
});

final cityReadyProvider = FutureProvider<SelectedCity>((ref) async {
  await ref.watch(appBootstrapProvider.future);
  return ref.read(selectedCityProvider);
});
