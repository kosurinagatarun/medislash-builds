/// Legacy WebView-era URL helpers (unused by native GoRouter app).
/// Prefer [RoutePaths] for in-app navigation.
abstract final class AppUrls {
  static const String origin = 'https://medislash.in';
  static const String home = '$origin/';
  static const String explore = '$origin/doctors';
  static const String account = '$origin/profile';

  static final RegExp hostPattern = RegExp(
    r'(www\.)?medislash\.in$',
    caseSensitive: false,
  );
}
