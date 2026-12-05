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
  ('1-home', '/'),
  ('2-doctors', '/doctors'),
  ('3-doctor-profile', '/doctor/887'),
  ('4-hospitals', '/hospitals'),
  ('5-labs', '/diagnostics'),
  ('6-map', '/map'),
  ('7-departments', '/departments'),
  ('8-home-care', '/home-care'),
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

  // App Store screenshots: give photos and the map time to load.
  for (final (name, path) in _screens) {
    await open(path);
    await _shot(name, settle: 30);
  }
  _mark('END');
  debugPrint('SHOT_END');
}
