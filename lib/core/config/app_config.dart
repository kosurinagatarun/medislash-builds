import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/api/catalog_cache.dart';

final appConfigProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  try {
    return await cachedList(ref, ApiEndpoints.configurations);
  } catch (_) {
    return const [];
  }
});

final maintenanceEnabledProvider = Provider<bool>((ref) {
  final config = ref.watch(appConfigProvider).valueOrNull;
  if (config == null) return false;
  final app = defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
  return ['web', app].any((p) => configValue(config, '${p}_technical_issue_enable') == 'true');
});

final appNameProvider = Provider<String>((ref) {
  final config = ref.watch(appConfigProvider).valueOrNull;
  final item = config?.where((e) => e['id_name'] == 'app_name').firstOrNull;
  return item?['value']?.toString() ?? 'Medislash';
});

/// Same key the website MapView reads: configurations `google_map_api_key`.
final googleMapApiKeyProvider = Provider<String>((ref) {
  final config = ref.watch(appConfigProvider).valueOrNull;
  return configValue(config, 'google_map_api_key').trim();
});

String configValue(List<Map<String, dynamic>>? config, String idName, [String fallback = '']) {
  if (config == null) return fallback;
  final item = config.where((e) => e['id_name'] == idName).firstOrNull;
  return item?['value']?.toString() ?? fallback;
}

extension _FirstOrNull<E> on Iterable<E> {
  E? get firstOrNull {
    final it = iterator;
    if (!it.moveNext()) return null;
    return it.current;
  }
}
