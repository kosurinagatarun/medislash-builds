// Screenshot tour of public screens, used only by the compare build. No sign-in, no forms.
import "dart:io";

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "package:medislashapk/app.dart";
import "package:medislashapk/core/routing/app_router.dart";
import "package:medislashapk/core/theme/app_theme.dart";
import "package:medislashapk/core/theme/appearance.dart";
import "package:medislashapk/features/onboarding/data/onboarding_providers.dart";

const _tabs = {'/', '/doctors', '/map', '/diagnostics', '/hospitals'};

const _screens = <(String, String)>[
  ('01-home', '/'),
  ('02-doctors', '/doctors'),
  ('03-map', '/map'),
  ('04-labs', '/diagnostics'),
  ('05-hospitals', '/hospitals'),
  ('06-departments', '/departments'),
  ('07-doctor-profile', '/doctor/887'),
  ('08-search', '/search?q=cardiologist'),
  ('10-ambulance', '/ambulance-service'),
  ('11-home-care', '/home-care'),
  ('12-login', '/login'),
  ('13-signup', '/signup'),
  ('14-appearance', '/appearance'),
  ('15-about', '/about-us'),
];

/// The iPhone run reads this file; Android reads the log.
void _mark(String value) => File('${Directory.systemTemp.path}/shot.txt').writeAsStringSync(value);

Future<void> _wait(int seconds) => Future<void>.delayed(Duration(seconds: seconds));

Future<void> _shot(String name, {int settle = 14}) async {
  await _wait(settle);
  _mark(name);
  debugPrint('SHOT_NOW $name');
  await _wait(8);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppColors.dark = false;
  final container = ProviderContainer(
    overrides: [
      onboardingDoneProvider.overrideWith((ref) => true),
      appearanceProvider.overrideWith((ref) => AppAppearance.light),
    ],
  );
  runApp(UncontrolledProviderScope(container: container, child: const MedislashApp()));
  await _wait(5);
  _mark('READY');
  debugPrint('SHOT_READY');
  await _wait(25);

  Future<void> open(String path) async {
    final router = container.read(appRouterProvider);
    if (_tabs.contains(path)) {
      router.go(path);
    } else {
      router.go('/');
      await _wait(1);
      router.push(path);
    }
  }

  for (final (name, path) in _screens) {
    await open(path);
    await _shot(name);
  }
  container.read(appearanceProvider.notifier).state = AppAppearance.dark;
  await open('/');
  await _shot('16-home-dark');
  await open('/doctors');
  await _shot('17-doctors-dark');
  container.read(appearanceProvider.notifier).state = AppAppearance.light;
  // Last of the signed-out screens, because the Android emulator dropped around here before.
  await open('/lab-tests');
  await _shot('09-lab-tests');
  container.read(onboardingDoneProvider.notifier).state = false;
  await _shot('18-welcome');
  _mark('END');
  debugPrint('SHOT_END');
}
