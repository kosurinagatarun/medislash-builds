import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

var _warmed = false;

/// Starts the web engine and caches the map script before the Map tab is first opened.
/// It draws no map (so nothing is billed) and asks for no permission.
void warmUpMaps(String apiKey) {
  if (_warmed || apiKey.isEmpty || kIsWeb || Platform.environment.containsKey('FLUTTER_TEST')) return;
  _warmed = true;
  final key = apiKey.replaceAll(RegExp(r'[^A-Za-z0-9_\-]'), '');
  Timer(const Duration(seconds: 3), () async {
    try {
      final view = HeadlessInAppWebView(
        initialData: InAppWebViewInitialData(
          data: '<!DOCTYPE html><html><body><script async src="https://maps.googleapis.com/maps/api/js?key=$key&loading=async"></script></body></html>',
          baseUrl: WebUri('https://mobileapp.medislash.in/'),
        ),
      );
      await view.run();
      Timer(const Duration(seconds: 12), () => unawaited(view.dispose()));
    } catch (_) {
      // Only a head start: the Map tab loads normally without it.
    }
  });
}
