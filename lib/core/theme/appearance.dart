import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Light, dark, or follow the phone. Kept on this device.
enum AppAppearance { light, dark, system }

const _key = 'medislash_appearance';

final appearanceProvider = StateProvider<AppAppearance>((ref) => AppAppearance.light);

Future<AppAppearance> loadAppearance() async {
  final prefs = await SharedPreferences.getInstance();
  final saved = prefs.getString(_key);
  return AppAppearance.values.firstWhere((a) => a.name == saved, orElse: () => AppAppearance.light);
}

Future<void> setAppearance(WidgetRef ref, AppAppearance value) async {
  ref.read(appearanceProvider.notifier).state = value;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_key, value.name);
}

bool isDarkFor(AppAppearance appearance, Brightness platform) => switch (appearance) {
      AppAppearance.light => false,
      AppAppearance.dark => true,
      AppAppearance.system => platform == Brightness.dark,
    };

/// Colour tokens are plain getters, so every mounted widget has to build again
/// when the brightness flips. State and navigation are kept.
void rebuildDescendants(BuildContext context) {
  void visit(Element element) {
    element.markNeedsBuild();
    element.visitChildren(visit);
  }

  (context as Element).visitChildren(visit);
}
