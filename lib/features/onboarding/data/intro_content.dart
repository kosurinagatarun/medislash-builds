import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:medislashapk/core/api/api_client.dart';

/// What staff changed on one welcome page in the portal. Null means "keep the built-in value".
@immutable
final class IntroOverride {
  const IntroOverride({
    required this.page,
    this.title,
    this.body,
    this.button,
    this.imageUrl,
    this.cutOut,
    this.chip1Title,
    this.chip1Line,
    this.chip2Title,
    this.chip2Line,
  });

  final int page; // 1..3
  final String? title;
  final String? body;
  final String? button;
  final String? imageUrl;
  final bool? cutOut;
  final String? chip1Title;
  final String? chip1Line;
  final String? chip2Title;
  final String? chip2Line;

  List<Object?> get _all => [page, title, body, button, imageUrl, cutOut, chip1Title, chip1Line, chip2Title, chip2Line];

  @override
  bool operator ==(Object other) => other is IntroOverride && listEquals(_all, other._all);

  @override
  int get hashCode => Object.hashAll(_all);

  static String? _text(Object? v) {
    if (v is! String) return null;
    final t = v.trim();
    return t.isEmpty ? null : t;
  }

  static String? _url(Object? v) {
    final t = _text(v);
    if (t == null) return null;
    final uri = Uri.tryParse(t);
    return uri != null && uri.hasAuthority && (uri.scheme == 'https' || uri.scheme == 'http') ? t : null;
  }

  static IntroOverride? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final page = raw['page'];
    final n = page is num ? page.toInt() : int.tryParse('$page');
    if (n == null || n < 1 || n > 3) return null;
    final chips = raw['chips'] is List ? raw['chips'] as List : const [];
    Map? chip(int i) => i < chips.length && chips[i] is Map ? chips[i] as Map : null;
    return IntroOverride(
      page: n,
      title: _text(raw['title']),
      body: _text(raw['body']),
      button: _text(raw['button']),
      imageUrl: _url(raw['image_url']),
      cutOut: raw['cut_out'] is bool ? raw['cut_out'] as bool : null,
      chip1Title: _text(chip(0)?['title']),
      chip1Line: _text(chip(0)?['line']),
      chip2Title: _text(chip(1)?['title']),
      chip2Line: _text(chip(1)?['line']),
    );
  }
}

/// Reads the server answer (`{"pages":[...]}`); anything unusable gives an empty list.
List<IntroOverride> parseIntroOverrides(String raw) {
  try {
    final data = jsonDecode(raw);
    final pages = data is Map ? data['pages'] : null;
    if (pages is! List) return const [];
    final out = <int, IntroOverride>{};
    for (final p in pages) {
      final o = IntroOverride.fromJson(p);
      if (o != null) out[o.page] = o;
    }
    return out.values.toList();
  } catch (_) {
    return const [];
  }
}

const kIntroCacheKey = 'ms_intro_pages_json';

/// Fetches the answer text. Replaceable in tests.
typedef IntroFetcher = Future<String> Function();

Future<String> _fetchFromServer() async {
  final dio = Dio(BaseOptions(
    baseUrl: normalizeApiBaseUrl(kApiBaseUrl),
    connectTimeout: const Duration(seconds: 4),
    receiveTimeout: const Duration(seconds: 4),
    responseType: ResponseType.plain,
    headers: const {'Accept': 'application/json'},
  ));
  final res = await dio.get<String>('public/app-intro');
  if (res.statusCode != 200 || res.data == null) throw StateError('intro ${res.statusCode}');
  return res.data!;
}

/// The saved welcome content: last good copy at once, a fresh one when the server answers.
/// The pages never wait for it, and any failure leaves what is already there.
final class IntroOverridesNotifier extends Notifier<List<IntroOverride>> {
  IntroOverridesNotifier({IntroFetcher? fetcher}) : _fetcher = fetcher ?? _fetchFromServer;

  final IntroFetcher _fetcher;

  @override
  List<IntroOverride> build() {
    unawaited(_load());
    return const [];
  }

  Future<void> _load() async {
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString(kIntroCacheKey);
      if (cached != null) state = parseIntroOverrides(cached);
    } catch (_) {}
    try {
      final raw = await _fetcher().timeout(const Duration(seconds: 6));
      // Only a well-formed answer replaces the saved copy (an empty list is valid: nothing edited).
      final data = jsonDecode(raw);
      if (data is Map && data['pages'] is List) {
        final fresh = parseIntroOverrides(raw);
        await prefs?.setString(kIntroCacheKey, raw);
        if (!listEquals(fresh, state)) state = fresh;
      }
    } catch (_) {
      // Offline, slow or odd answer: keep showing what we have.
    }
  }
}

final introOverridesProvider = NotifierProvider<IntroOverridesNotifier, List<IntroOverride>>(IntroOverridesNotifier.new);
