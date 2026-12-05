import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import 'package:medislashapk/core/api/website_api.dart';

typedef CatalogRows = List<Map<String, dynamic>>;

final class _Entry {
  _Entry(this.rows, this.savedAt, {this.checkedAt});

  final CatalogRows rows;
  final DateTime savedAt;

  /// Last time the server confirmed these rows in this app session.
  DateTime? checkedAt;
}

/// Public catalog lists (doctors, hospitals, departments…) open from the last
/// saved copy and refresh from the server in the background, so repeat visits
/// do not wait for the network. Never use it for signed-in or booking data.
final class CatalogCache {
  CatalogCache({this.directory, this.clock = DateTime.now});

  static final CatalogCache instance = CatalogCache();

  /// Overrides the on-disk location (tests).
  final Future<Directory?> Function()? directory;
  final DateTime Function() clock;

  /// Older copies are not shown while online.
  static const maxAge = Duration(hours: 24);

  /// A copy checked this recently is not requested again.
  static const freshFor = Duration(seconds: 60);

  final _memory = <String, _Entry>{};
  final _refreshing = <String, Future<bool>>{};

  Future<CatalogRows> get(
    String key,
    Future<CatalogRows> Function() fetch, {
    void Function()? onChanged,
  }) async {
    final entry = _memory[key] ?? await _read(key);
    final now = clock();

    if (entry == null) return _fetchAndStore(key, fetch);

    if (now.difference(entry.savedAt) > maxAge && entry.checkedAt == null) {
      try {
        return await _fetchAndStore(key, fetch);
      } catch (_) {
        // Offline: an old list is better than an error screen.
        return List.of(entry.rows);
      }
    }

    final checked = entry.checkedAt;
    if (checked == null || now.difference(checked) > freshFor) {
      unawaited(refresh(key, fetch).then((changed) {
        if (changed) onChanged?.call();
      }));
    }
    return List.of(entry.rows);
  }

  /// Fetches again; true when the rows differ from the saved copy.
  Future<bool> refresh(String key, Future<CatalogRows> Function() fetch) {
    return _refreshing.putIfAbsent(key, () async {
      try {
        final before = _memory[key];
        final rows = await fetch();
        // An empty answer never replaces a good list.
        if (rows.isEmpty) return false;
        final changed = before == null ||
            await compute(_encode, rows) != await compute(_encode, before.rows);
        if (changed) {
          await _store(key, rows);
        } else {
          before.checkedAt = clock();
        }
        return changed;
      } catch (_) {
        return false;
      } finally {
        _refreshing.remove(key);
      }
    });
  }

  Future<CatalogRows> _fetchAndStore(String key, Future<CatalogRows> Function() fetch) async {
    final rows = await fetch();
    if (rows.isNotEmpty) await _store(key, rows);
    return rows;
  }

  Future<void> _store(String key, CatalogRows rows) async {
    final now = clock();
    _memory[key] = _Entry(rows, now, checkedAt: now);
    try {
      final file = await _file(key);
      if (file == null) return;
      final body = await compute(_encode, {'saved_at': now.millisecondsSinceEpoch, 'rows': rows});
      final temp = File('${file.path}.tmp');
      await temp.writeAsString(body, flush: true);
      await temp.rename(file.path);
    } catch (_) {
      // The cache is optional.
    }
  }

  Future<_Entry?> _read(String key) async {
    try {
      final file = await _file(key);
      if (file == null || !await file.exists()) return null;
      final decoded = await compute(_decode, await file.readAsString());
      if (decoded is! Map || decoded['rows'] is! List) return null;
      final rows = <Map<String, dynamic>>[
        for (final row in decoded['rows'] as List)
          if (row is Map) Map<String, dynamic>.from(row),
      ];
      final savedAt = decoded['saved_at'];
      if (rows.isEmpty || savedAt is! int) return null;
      return _memory[key] = _Entry(rows, DateTime.fromMillisecondsSinceEpoch(savedAt));
    } catch (_) {
      return null;
    }
  }

  Future<File?> _file(String key) async {
    final Directory? base;
    if (directory != null) {
      base = await directory!();
    } else if (kIsWeb) {
      base = null;
    } else {
      base = Directory('${(await getApplicationCacheDirectory()).path}/catalog_v1');
    }
    if (base == null) return null;
    if (!await base.exists()) await base.create(recursive: true);
    return File('${base.path}/${base64Url.encode(utf8.encode(key))}.json');
  }
}

String _encode(Object? value) => jsonEncode(value);

Object? _decode(String raw) => jsonDecode(raw);

String catalogKey(String endpoint, Map<String, dynamic>? query) {
  if (query == null || query.isEmpty) return endpoint;
  final names = query.keys.toList()..sort();
  return '$endpoint?${names.map((n) => '$n=${query[n]}').join('&')}';
}

/// [WebsiteApi.getList] for public catalog data, answered from [CatalogCache].
/// The calling provider rebuilds itself when the server copy turns out newer.
Future<CatalogRows> cachedList(
  Ref ref,
  String endpoint, {
  Map<String, dynamic>? query,
}) {
  var disposed = false;
  ref.onDispose(() => disposed = true);
  // Capture the client now: `ref` must not be used after a rebuild.
  final request = WebsiteApi.listRequest(ref, endpoint, query: query);
  return CatalogCache.instance.get(
    catalogKey(endpoint, query),
    request,
    onChanged: () {
      if (!disposed) ref.invalidateSelf();
    },
  );
}
