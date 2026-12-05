import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app version whose welcome pages were last finished.
const kOnboardingSeenKey = 'ms_onboarding_seen_version';

/// Seeded from SharedPreferences in [main] via [ProviderScope.overrides].
final onboardingDoneProvider = StateProvider<bool>((ref) => false);

Future<String> _appVersion() async {
  try {
    final info = await PackageInfo.fromPlatform();
    return '${info.version}+${info.buildNumber}';
  } catch (_) {
    return 'unknown';
  }
}

/// The welcome pages show after a fresh install and again after every update.
Future<bool> loadOnboardingDone() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString(kOnboardingSeenKey) == await _appVersion();
}

Future<void> completeOnboarding(WidgetRef ref) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(kOnboardingSeenKey, await _appVersion());
  ref.read(onboardingDoneProvider.notifier).state = true;
}
