import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:medislashapk/core/location/selected_city_provider.dart';
import 'package:medislashapk/features/home/presentation/city_screens.dart';

/// Opens the city picker and updates [selectedCityProvider].
/// Pass [onChanged] to invalidate city-dependent providers after selection.
Future<void> showCityPickerSheet(
  BuildContext context,
  WidgetRef ref, {
  VoidCallback? onChanged,
}) async {
  final router = GoRouter.maybeOf(context);
  final notifier = ref.read(selectedCityProvider.notifier);
  final pick = await Navigator.of(context, rootNavigator: true).push<CityPick>(
    MaterialPageRoute<CityPick>(builder: (_) => const CityPickerScreen()),
  );
  if (pick == null) return;
  final city = pick.city;
  if (city != null) {
    await notifier.setCity(city);
    onChanged?.call();
  }
  if (pick.open != null) router?.push(pick.open!);
}
