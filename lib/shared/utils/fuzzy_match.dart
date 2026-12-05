/// Spelling-tolerant text matching for local lists. Used only when the exact match finds nothing,
/// so "vijya" still finds "Vijaya Diagnostics" and "thyrid" finds "Thyroid profile".

/// Edit distance between [a] and [b], giving up (returns `max + 1`) once it exceeds [max].
int editDistance(String a, String b, {int max = 3}) {
  if ((a.length - b.length).abs() > max) return max + 1;
  if (a == b) return 0;
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0);
    cur[0] = i;
    var rowMin = cur[0];
    for (var j = 1; j <= b.length; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      var v = prev[j - 1] + cost;
      if (prev[j] + 1 < v) v = prev[j] + 1;
      if (cur[j - 1] + 1 < v) v = cur[j - 1] + 1;
      cur[j] = v;
      if (v < rowMin) rowMin = v;
    }
    if (rowMin > max) return max + 1;
    prev = cur;
  }
  return prev[b.length];
}

final _splitter = RegExp(r'[^a-z0-9]+');

List<String> _words(String text) =>
    text.toLowerCase().split(_splitter).where((w) => w.isNotEmpty).toList();

/// Edit distance allowed for a typed word of [length] letters.
int _allowed(int length) => length <= 6 ? 1 : (length <= 10 ? 2 : 3);

/// True when every typed word is found in [haystack], exactly or with a small spelling mistake.
/// Words of three letters or fewer must match exactly.
bool fuzzyMatches(String haystack, String query) {
  final hay = haystack.toLowerCase();
  final tokens = _words(query);
  if (tokens.isEmpty) return false;
  List<String>? hayWords;
  for (final token in tokens) {
    if (hay.contains(token)) continue;
    if (token.length < 4) return false;
    hayWords ??= _words(hay);
    final max = _allowed(token.length);
    var found = false;
    for (final w in hayWords) {
      if (editDistance(token, w, max: max) <= max) {
        found = true;
        break;
      }
      // Typed word is the start of a longer word, with a mistake in it ("cardiolo" style).
      if (w.length > token.length &&
          editDistance(token, w.substring(0, token.length), max: max) <= max) {
        found = true;
        break;
      }
    }
    if (!found) return false;
  }
  return true;
}
