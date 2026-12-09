/// True when every word of [query] appears somewhere in the [parts] of an item.
/// An empty query matches nothing, so callers can tell "no search" from "a hit".
bool searchHit(String query, Iterable<Object?> parts) {
  final words = query.toLowerCase().split(RegExp(r'[^a-z0-9]+')).where((w) => w.length > 1).toList();
  if (words.isEmpty) return false;
  final hay = parts.map((p) => '${p ?? ''}').join(' ').toLowerCase();
  // 'cardiologist' should find 'Cardiology': long words also match without their last three letters.
  return words.every((w) => hay.contains(w) || (w.length >= 7 && hay.contains(w.substring(0, w.length - 3))));
}

/// Items that match [query] first, the rest after, each group keeping its order.
List<T> matchesFirst<T>(List<T> items, String query, Iterable<Object?> Function(T) parts) {
  if (query.trim().isEmpty) return items;
  final hit = <T>[], rest = <T>[];
  for (final i in items) {
    (searchHit(query, parts(i)) ? hit : rest).add(i);
  }
  return [...hit, ...rest];
}
