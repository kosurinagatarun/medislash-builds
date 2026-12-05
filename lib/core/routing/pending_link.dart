/// A link that arrived while the welcome pages were still to be shown.
abstract final class PendingLink {
  static String? _path;

  static void keep(String path) => _path = path;

  static String? take() {
    final path = _path;
    _path = null;
    return path;
  }
}

/// Bottom tabs replace the screen; everything else opens on top of Home so Back works.
const kTabPaths = {'/', '/doctors', '/map', '/diagnostics', '/hospitals'};
