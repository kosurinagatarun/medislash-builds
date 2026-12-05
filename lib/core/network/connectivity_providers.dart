import "dart:async";

import "package:connectivity_plus/connectivity_plus.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

/// Emits connectivity updates for the connectivity_plus plugin.
final connectivityStreamProvider =
    StreamProvider.autoDispose<List<ConnectivityResult>>((ref) async* {
      final connectivity = Connectivity();
      // Cold start: Android often reports [none] before the radio is ready.
      yield [ConnectivityResult.wifi];
      await Future<void>.delayed(const Duration(milliseconds: 450));
      final first = await connectivity.checkConnectivity();
      if (!isOnline(first)) {
        await Future<void>.delayed(const Duration(milliseconds: 600));
        yield await connectivity.checkConnectivity();
      } else {
        yield first;
      }
      yield* connectivity.onConnectivityChanged;
    });

/// connectivity_plus v6+: when offline the list is exactly `[none]`.
bool isOnline(List<ConnectivityResult> results) {
  return !results.contains(ConnectivityResult.none);
}
