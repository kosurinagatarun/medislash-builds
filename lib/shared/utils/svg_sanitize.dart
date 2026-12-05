/// flutter_svg cannot parse CSS `<style>` blocks. Inline simple class rules.
String sanitizeSvgForFlutter(String raw) {
  var svg = raw.trim();
  if (svg.isEmpty) return svg;

  final classStyles = <String, Map<String, String>>{};
  final styleBlock = RegExp(r'<style[^>]*>([\s\S]*?)</style>', caseSensitive: false);
  for (final match in styleBlock.allMatches(svg)) {
    final css = match.group(1) ?? '';
    for (final rule in RegExp(r'\.([A-Za-z0-9_-]+)\s*\{([^}]*)\}').allMatches(css)) {
      final className = rule.group(1)!;
      final body = rule.group(2) ?? '';
      final props = <String, String>{};
      for (final part in body.split(';')) {
        final idx = part.indexOf(':');
        if (idx <= 0) continue;
        final key = part.substring(0, idx).trim().toLowerCase();
        final value = part.substring(idx + 1).trim();
        if (value.isEmpty) continue;
        if (key == 'fill' ||
            key == 'stroke' ||
            key == 'stroke-width' ||
            key == 'stroke-opacity' ||
            key == 'fill-opacity' ||
            key == 'opacity' ||
            key == 'stroke-linecap' ||
            key == 'stroke-linejoin') {
          props[key] = value;
        }
      }
      if (props.isNotEmpty) classStyles[className] = props;
    }
  }

  svg = svg.replaceAll(styleBlock, '');
  svg = svg.replaceAll(RegExp(r'<style[^>]*/>', caseSensitive: false), '');

  if (classStyles.isEmpty) return svg;

  return svg.replaceAllMapped(
    RegExp(r'<([A-Za-z]+)([^>]*?)(/?)>'),
    (m) {
      final tag = m.group(1)!;
      final attrs = m.group(2) ?? '';
      final selfClose = m.group(3) ?? '';
      final classMatch = RegExp(r'''class\s*=\s*["']([^"']+)["']''', caseSensitive: false).firstMatch(attrs);
      if (classMatch == null) return m.group(0)!;

      final classes = classMatch.group(1)!.split(RegExp(r'\s+')).where((c) => c.isNotEmpty);
      final merged = <String, String>{};
      for (final c in classes) {
        final props = classStyles[c];
        if (props != null) merged.addAll(props);
      }
      if (merged.isEmpty) return m.group(0)!;

      var nextAttrs = attrs;
      for (final entry in merged.entries) {
        final key = entry.key;
        final already = RegExp('$key\\s*=', caseSensitive: false).hasMatch(nextAttrs);
        if (already) continue;
        nextAttrs = ' $key="${entry.value}"$nextAttrs';
      }
      return '<$tag$nextAttrs$selfClose>';
    },
  );
}
