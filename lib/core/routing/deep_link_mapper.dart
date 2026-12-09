/// Maps website URLs and notification payloads to in-app go_router paths.
abstract final class DeepLinkMapper {
  static const allowedHosts = {'medislash.in', 'www.medislash.in'};

  static String? mapUri(Uri uri) {
    if (uri.scheme == 'medislash') {
      final path = uri.path.isEmpty ? '/' : uri.path;
      final query = uri.query.isEmpty ? '' : '?${uri.query}';
      return '$path$query';
    }
    if (isWebsite(uri)) return _mapWebsitePath(uri);
    return null;
  }

  static bool isWebsite(Uri uri) => (uri.scheme == 'https' || uri.scheme == 'http') && allowedHosts.contains(uri.host.toLowerCase());

  static String? mapPayload(String? payload) {
    if (payload == null || payload.trim().isEmpty) return null;
    final trimmed = payload.trim();
    if (trimmed.startsWith('/')) return trimmed;
    try {
      return mapUri(Uri.parse(trimmed));
    } catch (_) {
      return null;
    }
  }

  /// Website pages that exist in the app, by their first part, with how many more parts they take.
  static const _pages = <String, List<int>>{
    'search': [0], 'login': [0], 'signup': [0], 'doctors': [0, 1], 'doctor': [1], 'book-appointment': [0],
    'appointment-success': [1], 'departments': [0], 'department': [1], 'hospitals': [0, 2], 'hospital': [2],
    'appointments': [0], 'notifications': [0], 'appointment': [1, 2], 'diagnostics': [0, 1, 2, 3],
    'lab-tests': [0], 'lab-test': [1], 'profile': [0], 'vitals': [0, 1], 'prescriptions': [0], 'files': [0],
    'health-records': [0], 'my-doctor-questions': [0, 1], 'ask-a-specialist': [0, 1], 'second-opinion': [0],
    'ambulance-service': [0], 'home-care': [0, 1], 'contact-us': [0], 'faq': [0], 'about-us': [0],
    'privacy-policy': [0], 'terms-and-conditions': [0], 'payment-policy': [0], 'legal': [0],
    'family-members': [0], 'family-member': [1], 'locations': [1], 'coupon': [1],
  };

  /// Null means the app has no screen for this page.
  static String? _mapWebsitePath(Uri uri) {
    final parts = uri.pathSegments.where((p) => p.isNotEmpty).toList();
    String path(List<String> p) => '/${p.map(Uri.encodeComponent).join('/')}';
    final query = uri.query.isEmpty ? '' : '?${uri.query}';
    if (parts.isEmpty || (parts.length == 1 && parts.first == 'home')) return '/';
    final head = parts.first == 'Login' ? 'login' : parts.first;
    // Older website addresses that carry a name before the id.
    if (head == 'department' && parts.length == 3) return '${path(['department', parts[2]])}$query';
    if (head == 'book-appointment' && parts.length == 3) return '/book-appointment?doctorId=${Uri.encodeQueryComponent(parts[1])}';
    if (head == 'ask-medislash') return path(['ask-a-specialist', ...parts.skip(1)]);
    final allowed = _pages[head];
    if (allowed == null || !allowed.contains(parts.length - 1)) return null;
    return '${path([head, ...parts.skip(1)])}$query';
  }
}
