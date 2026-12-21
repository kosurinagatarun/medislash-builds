import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _diagnosticsCartKey = 'diagnostics_cart_v1';

String _normCentreId(dynamic value) {
  final s = '${value ?? ''}'.trim();
  if (s.isEmpty) return '';
  final lower = s.toLowerCase();
  if (lower == 'null' || lower == 'nan' || lower == 'undefined') return '';
  return s;
}

/// Resolves diagnostic centre id from cart line (top-level or extra metadata).
String cartItemCentreId(CartItem item) {
  for (final candidate in [
    item.centreId,
    item.extra['diagnostic_centre_id'],
    item.extra['centre_id'],
    item.extra['lab_id'],
  ]) {
    final id = _normCentreId(candidate);
    if (id.isNotEmpty) return id;
  }
  return '';
}

/// Name of the lab a cart line was added from.
String cartItemLabName(CartItem item) => '${item.extra['labName'] ?? item.extra['centre_name'] ?? ''}'.trim();

/// Name of the lab the cart belongs to ('' when unknown).
String diagnosticsCartLabName(List<CartItem> cart) {
  for (final item in cart) {
    final n = cartItemLabName(item);
    if (n.isNotEmpty) return n;
  }
  return '';
}

/// First usable centre id found in the diagnostics cart.
String diagnosticsCartCentreId(List<CartItem> cart) {
  for (final item in cart) {
    final id = cartItemCentreId(item);
    if (id.isNotEmpty) return id;
  }
  return '';
}

CartItem _withResolvedCentre(CartItem item) {
  final resolved = cartItemCentreId(item);
  if (resolved.isEmpty) return item;
  final extra = Map<String, dynamic>.from(item.extra);
  extra.putIfAbsent('diagnostic_centre_id', () => resolved);
  if (_normCentreId(item.centreId) == resolved &&
      item.extra['diagnostic_centre_id'] != null) {
    return item;
  }
  return CartItem(
    id: item.id,
    name: item.name,
    price: item.price,
    quantity: item.quantity,
    centreId: resolved,
    extra: extra,
  );
}

final class CartItem {
  const CartItem({
    required this.id,
    required this.name,
    required this.price,
    this.quantity = 1,
    this.centreId,
    this.extra = const {},
  });

  final dynamic id;
  final String name;
  final double price;
  final int quantity;
  final dynamic centreId;
  final Map<String, dynamic> extra;

  double get lineTotal => price * quantity;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'price': price,
        'quantity': quantity,
        'centreId': centreId,
        'extra': extra,
      };

  factory CartItem.fromJson(Map<String, dynamic> json) {
    final extra = Map<String, dynamic>.from(json['extra'] as Map? ?? {});
    final centreId = _normCentreId(
      json['centreId'] ??
          json['centre_id'] ??
          extra['diagnostic_centre_id'] ??
          extra['centre_id'],
    );
    if (centreId.isNotEmpty) {
      extra.putIfAbsent('diagnostic_centre_id', () => centreId);
    }
    return CartItem(
      id: json['id'],
      name: json['name']?.toString() ?? '',
      price: (json['price'] as num?)?.toDouble() ?? 0,
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      centreId: centreId.isEmpty ? null : centreId,
      extra: extra,
    );
  }
}

final diagnosticsCartProvider =
    StateNotifierProvider<DiagnosticsCartNotifier, List<CartItem>>(
  (ref) => DiagnosticsCartNotifier(),
);

final diagnosticsCartTotalProvider = Provider<double>((ref) {
  return ref.watch(diagnosticsCartProvider).fold(0, (sum, e) => sum + e.lineTotal);
});

final class DiagnosticsCartNotifier extends StateNotifier<List<CartItem>> {
  DiagnosticsCartNotifier() : super(const []) {
    _loadFuture = _load();
  }

  Future<void>? _loadFuture;
  bool _mutatedBeforeHydrate = false;

  Future<void> _ensureLoaded() async {
    await _loadFuture;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_diagnosticsCartKey);
    if (raw == null) return;
    try {
      final list = (jsonDecode(raw) as List)
          .whereType<Map>()
          .map((e) => _withResolvedCentre(CartItem.fromJson(Map<String, dynamic>.from(e))))
          .toList();
      // Don't clobber cart mutations that raced ahead of prefs hydration.
      if (_mutatedBeforeHydrate) return;
      state = list;
    } catch (_) {}
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _diagnosticsCartKey,
      jsonEncode(state.map((e) => e.toJson()).toList()),
    );
  }

  /// True when cart is empty or every line belongs to [centreId] (one lab per cart, like one
  /// restaurant per Swiggy cart). A line with no centre id is matched by lab name instead; when
  /// that is unknown too the cart is treated as another lab, so the user is asked.
  bool isSameCentre(dynamic centreId, {String labName = ''}) {
    if (state.isEmpty) return true;
    final key = _normCentreId(centreId);
    final name = labName.trim().toLowerCase();
    return state.every((e) {
      final existing = cartItemCentreId(e);
      if (existing.isNotEmpty && key.isNotEmpty) return existing == key;
      final other = cartItemLabName(e).toLowerCase();
      return name.isNotEmpty && other.isNotEmpty && other == name;
    });
  }

  bool _sameLine(CartItem a, CartItem b) {
    final aPkg = a.extra['is_package'] == true;
    final bPkg = b.extra['is_package'] == true;
    return aPkg == bPkg && '${a.id}' == '${b.id}';
  }

  Future<void> add(CartItem item) async {
    _mutatedBeforeHydrate = true;
    await _ensureLoaded();
    final normalized = _withResolvedCentre(item);
    final existing = state.indexWhere((e) => _sameLine(e, normalized));
    if (existing >= 0) {
      final current = _withResolvedCentre(state[existing]);
      final centre = _normCentreId(normalized.centreId) != ''
          ? normalized.centreId
          : current.centreId;
      state = [
        ...state.sublist(0, existing),
        CartItem(
          id: current.id,
          name: current.name,
          price: normalized.price,
          quantity: current.quantity + normalized.quantity,
          centreId: centre,
          extra: {
            ...current.extra,
            ...normalized.extra,
            if (_normCentreId(centre).isNotEmpty) 'diagnostic_centre_id': centre,
          },
        ),
        ...state.sublist(existing + 1),
      ];
    } else {
      state = [...state, normalized];
    }
    await _persist();
  }

  /// Clears cart and adds [item] (used when switching labs).
  Future<void> replaceWith(CartItem item) async {
    _mutatedBeforeHydrate = true;
    await _ensureLoaded();
    state = [_withResolvedCentre(item)];
    await _persist();
  }

  Future<void> replaceAllSynced(List<CartItem> items) async {
    _mutatedBeforeHydrate = true;
    await _ensureLoaded();
    state = items.map(_withResolvedCentre).toList();
    await _persist();
  }

  Future<void> setQuantity(dynamic id, int quantity, {bool? isPackage}) async {
    _mutatedBeforeHydrate = true;
    await _ensureLoaded();
    if (quantity <= 0) {
      await remove(id, isPackage: isPackage);
      return;
    }
    state = [
      for (final item in state)
        if (_matches(item, id, isPackage))
          CartItem(
            id: item.id,
            name: item.name,
            price: item.price,
            quantity: quantity,
            centreId: cartItemCentreId(item).isEmpty ? item.centreId : cartItemCentreId(item),
            extra: item.extra,
          )
        else
          item,
    ];
    await _persist();
  }

  /// A test and a package can share a number; [isPackage] says which one is meant.
  bool _matches(CartItem item, dynamic id, bool? isPackage) =>
      '${item.id}' == '$id' && (isPackage == null || (item.extra['is_package'] == true) == isPackage);

  Future<void> remove(dynamic id, {bool? isPackage}) async {
    _mutatedBeforeHydrate = true;
    await _ensureLoaded();
    state = state.where((e) => !_matches(e, id, isPackage)).toList();
    await _persist();
  }

  Future<void> clear() async {
    _mutatedBeforeHydrate = true;
    await _ensureLoaded();
    state = const [];
    await _persist();
  }
}

