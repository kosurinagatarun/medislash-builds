import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/config/app_config.dart';

const _softDismissKey = 'app_update_soft_dismissed_build';

/// Android/iOS update policy resolved from `app-config` API or `get_configurations`.
final class AppUpdatePolicy {
  const AppUpdatePolicy({
    required this.latestBuild,
    required this.minBuild,
    required this.forceUpdate,
    required this.softUpdateEnabled,
    required this.title,
    required this.message,
    required this.storeUrl,
    required this.latestVersion,
  });

  final int? latestBuild;
  final int? minBuild;
  final bool forceUpdate;
  final bool softUpdateEnabled;
  final String title;
  final String message;
  final String storeUrl;
  final String latestVersion;

  static const empty = AppUpdatePolicy(
    latestBuild: null,
    minBuild: null,
    forceUpdate: false,
    softUpdateEnabled: false,
    title: 'Update required',
    message: 'A new version of Medislash is required. Please update to continue using the app.',
    storeUrl: '',
    latestVersion: '',
  );
}

final class AppUpdateStatus {
  const AppUpdateStatus({
    required this.installedBuild,
    required this.installedVersion,
    required this.policy,
    required this.forceRequired,
    required this.softAvailable,
  });

  final int installedBuild;
  final String installedVersion;
  final AppUpdatePolicy policy;
  final bool forceRequired;
  final bool softAvailable;

  bool get needsUpdate => forceRequired || softAvailable;
}

int? _parseBuild(dynamic raw) {
  if (raw == null) return null;
  if (raw is int) return raw;
  if (raw is num) return raw.toInt();
  final s = raw.toString().trim();
  if (s.isEmpty) return null;
  return int.tryParse(s);
}

bool _parseBool(dynamic raw) {
  if (raw == true || raw == 1) return true;
  final s = raw?.toString().toLowerCase().trim();
  return s == 'true' || s == '1' || s == 'yes';
}

AppUpdatePolicy _policyFromAndroidMap(Map<String, dynamic> android, {String fallbackStore = ''}) {
  return AppUpdatePolicy(
    latestBuild: _parseBuild(android['latest_build'] ?? android['latestBuild']),
    minBuild: _parseBuild(android['min_build'] ?? android['minBuild']),
    forceUpdate: _parseBool(android['force_update'] ?? android['forceUpdate']),
    softUpdateEnabled: _parseBool(
      android['soft_update'] ?? android['update_box_enable'] ?? android['update_enabled'],
    ),
    title: (android['update_title'] ?? android['title'] ?? 'Update required').toString(),
    message: (android['update_message'] ??
            android['message'] ??
            'A new version of Medislash is required. Please update to continue using the app.')
        .toString(),
    storeUrl: (android['store_url'] ?? android['storeUrl'] ?? fallbackStore).toString().trim(),
    latestVersion: (android['latest_version'] ?? android['latestVersion'] ?? '').toString(),
  );
}

/// Each store has its own build numbers, so an iPhone must never follow the Android rules.
AppUpdatePolicy policyFromConfigRows(List<Map<String, dynamic>> rows, {required bool ios}) {
  final p = ios ? 'ios' : 'android';
  String v(String key, [String fb = '']) => configValue(rows, key, fb);
  final store = ios ? v('app_store_link') : v('play_store_link', 'https://play.google.com/store/apps/details?id=in.medislash.app');
  final force = _parseBool(v('${p}_force_update')) || _parseBool(v('${p}_force_update_box_enable'));
  final soft = _parseBool(v('${p}_update_box_enable'));
  return AppUpdatePolicy(
    latestBuild: _parseBuild(v('${p}_latest_build')),
    minBuild: _parseBuild(v('${p}_min_build')),
    forceUpdate: force,
    softUpdateEnabled: soft,
    title: v('${p}_update_title', force ? 'Update required' : 'Update available'),
    message: v(
      'android_update_message',
      force
          ? 'A new version of Medislash is required. Please update to continue using the app.'
          : 'A new version of Medislash is available. Please update for the latest features and fixes.',
    ),
    storeUrl: v('${p}_store_url', store),
    latestVersion: v('${p}_latest_version', v(ios ? 'ios_app_version' : 'android_android_app_version')),
  );
}

final appUpdatePolicyProvider = FutureProvider<AppUpdatePolicy>((ref) async {
  final config = await ref.watch(appConfigProvider.future);
  final ios = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  final platform = ios ? 'ios' : 'android';
  final playFallback = ios
      ? configValue(config, 'app_store_link')
      : configValue(config, 'play_store_link', 'https://play.google.com/store/apps/details?id=in.medislash.app');

  // Prefer dedicated public endpoint when backend ships it.
  for (final endpoint in [ApiEndpoints.appConfig, ApiEndpoints.appConfigAlt]) {
    try {
      final res = await ref.read(apiClientProvider).get(endpoint);
      final raw = res.mapData ?? (res.data is Map ? Map<String, dynamic>.from(res.data as Map) : null);
      if (raw == null || raw.isEmpty) continue;
      final android = raw[platform];
      if (android is Map) {
        final policy = _policyFromAndroidMap(Map<String, dynamic>.from(android), fallbackStore: playFallback);
        // Merge legacy checkbox flags from configurations when app-config omits soft box.
        final softLegacy = _parseBool(configValue(config, '${platform}_update_box_enable'));
        final forceLegacy = _parseBool(configValue(config, '${platform}_force_update_box_enable'));
        return AppUpdatePolicy(
          latestBuild: policy.latestBuild,
          minBuild: policy.minBuild,
          forceUpdate: policy.forceUpdate || forceLegacy,
          softUpdateEnabled: policy.softUpdateEnabled || softLegacy,
          title: policy.title,
          message: policy.message,
          storeUrl: policy.storeUrl.isNotEmpty ? policy.storeUrl : playFallback,
          latestVersion: policy.latestVersion,
        );
      }
      if (!ios && (raw.containsKey('latest_build') || raw.containsKey('min_build'))) {
        return _policyFromAndroidMap(raw, fallbackStore: playFallback);
      }
    } catch (_) {
      // Fall through to configurations.
    }
  }

  return policyFromConfigRows(config, ios: ios);
});

final packageInfoProvider = FutureProvider<PackageInfo>((ref) async {
  return PackageInfo.fromPlatform();
});

final appUpdateStatusProvider = FutureProvider<AppUpdateStatus>((ref) async {
  final info = await ref.watch(packageInfoProvider.future);
  final policy = await ref.watch(appUpdatePolicyProvider.future);
  final installed = int.tryParse(info.buildNumber) ?? 0;
  final min = policy.minBuild;
  final latest = policy.latestBuild;

  final behindLatest = latest != null && installed > 0 && installed < latest;
  final belowMin = min != null && installed > 0 && installed < min;

  // Debug builds should never be blocked by store policy (hot-reload often lags versionCode).
  if (kDebugMode) {
    debugPrint(
      'AppUpdate debug skip: installed=$installed (${info.version}), '
      'latest=$latest, min=$min, forceFlag=${policy.forceUpdate}',
    );
    return AppUpdateStatus(
      installedBuild: installed,
      installedVersion: info.version,
      policy: policy,
      forceRequired: false,
      softAvailable: false,
    );
  }

  // Force when below minimum, or when admin enabled force and build is behind.
  final forceRequired = belowMin || (policy.forceUpdate && behindLatest);
  // Soft/optional prompt only when update box is on, not already forcing.
  final softAvailable = !forceRequired && policy.softUpdateEnabled && behindLatest;

  return AppUpdateStatus(
    installedBuild: installed,
    installedVersion: info.version,
    policy: policy,
    forceRequired: forceRequired,
    softAvailable: softAvailable,
  );
});

/// Soft updates can be dismissed once per latest_build.
final softUpdateDismissedProvider = FutureProvider<bool>((ref) async {
  final status = await ref.watch(appUpdateStatusProvider.future);
  if (!status.softAvailable || status.policy.latestBuild == null) return true;
  final prefs = await SharedPreferences.getInstance();
  final dismissed = prefs.getInt(_softDismissKey);
  return dismissed == status.policy.latestBuild;
});

final forceUpdateRequiredProvider = Provider<bool>((ref) {
  return ref.watch(appUpdateStatusProvider).valueOrNull?.forceRequired ?? false;
});

Future<void> dismissSoftUpdate(WidgetRef ref) async {
  final status = await ref.read(appUpdateStatusProvider.future);
  final build = status.policy.latestBuild;
  if (build == null) return;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setInt(_softDismissKey, build);
  ref.invalidate(softUpdateDismissedProvider);
}

Future<void> openAppStore(AppUpdatePolicy policy) async {
  final fallback = Platform.isIOS
      ? 'https://apps.apple.com'
      : 'https://play.google.com/store/apps/details?id=in.medislash.app';
  final url = (policy.storeUrl.isNotEmpty ? policy.storeUrl : fallback).trim();
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (kDebugMode) {
    debugPrint('Opened store URL: $url');
  }
}
