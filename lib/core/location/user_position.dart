import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import 'package:medislashapk/shared/widgets/discovery_map_view.dart' show parseLatLng;

/// Where the phone is, or null when permission, the location service or the fix is missing.
/// Asked once per app run; a failed ask is tried again the next time a screen needs it.
final userPositionProvider = FutureProvider<({double lat, double lng})?>((ref) async {
  try {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) return null;
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    if (!kIsWeb) {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) return (lat: last.latitude, lng: last.longitude);
    }
    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: Duration(seconds: 10)),
    );
    return (lat: pos.latitude, lng: pos.longitude);
  } catch (_) {
    return null;
  }
});

/// Straight-line kilometres from [from] to a branch, or null when the branch has no coordinates.
double? kmFrom(({double lat, double lng}) from, Map<String, dynamic> item) {
  final at = parseLatLng(item);
  if (at == null) return null;
  return Geolocator.distanceBetween(from.lat, from.lng, at.$1, at.$2) / 1000;
}

/// Nearest first. Branches with no coordinates keep their order after the rest.
List<Map<String, dynamic>> nearestFirst(List<Map<String, dynamic>> items, ({double lat, double lng})? from) {
  if (from == null) return items;
  final withKm = [for (final (i, c) in items.indexed) (c, kmFrom(from, c), i)];
  withKm.sort((a, b) {
    if (a.$2 == null && b.$2 == null) return a.$3.compareTo(b.$3);
    if (a.$2 == null) return 1;
    if (b.$2 == null) return -1;
    final byKm = a.$2!.compareTo(b.$2!);
    return byKm != 0 ? byKm : a.$3.compareTo(b.$3);
  });
  return [for (final e in withKm) e.$1];
}

/// "850 m away" or "2.4 km away".
String? awayLabel(double? km) {
  if (km == null) return null;
  if (km < 1) return '${(km * 100).round() * 10} m away';
  return '${km < 10 ? km.toStringAsFixed(1) : km.round()} km away';
}
