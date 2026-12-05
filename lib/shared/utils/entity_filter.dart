import 'package:medislashapk/shared/utils/fuzzy_match.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';

/// Local list filter for catalog screens — matches [entityTitle] keys by default.
List<Map<String, dynamic>> filterEntities(
  List<Map<String, dynamic>> items,
  String query, {
  List<String> keys = const ['title', 'name', 'f_name', 'clinic_name', 'question', 'doctor_name', 'status', 'address'],
}) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return items;
  bool strict(Map<String, dynamic> item) {
    for (final key in keys) {
      final value = item[key]?.toString().toLowerCase() ?? '';
      if (value.contains(q)) return true;
    }
    final title = entityTitle(item, keys: keys.where((k) => k != 'question' && k != 'status').toList()).toLowerCase();
    return title.contains(q);
  }

  final exact = items.where(strict).toList();
  if (exact.isNotEmpty || q.length < 4) return exact;

  // Nothing matched exactly: allow small spelling mistakes ("thyrid" -> "Thyroid").
  return items.where((item) {
    final text = [
      for (final key in keys) item[key]?.toString() ?? '',
      entityTitle(item, keys: keys.where((k) => k != 'question' && k != 'status').toList()),
    ].join(' ');
    return fuzzyMatches(text, q);
  }).toList();
}
