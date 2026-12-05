import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/entity_widgets.dart';
import 'package:medislashapk/shared/widgets/network_media_image.dart';

final productsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final res = await ref.read(apiClientProvider).get(ApiEndpoints.getProducts);
  return res.listData;
});

final productCategoriesProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  try {
    final res = await ref.read(apiClientProvider).get(ApiEndpoints.getProductCategories);
    return res.listData;
  } catch (_) {
    return const [];
  }
});

final productDetailProvider =
    FutureProvider.family<Map<String, dynamic>, String>((ref, id) async {
  final res = await ref.read(apiClientProvider).get('${ApiEndpoints.getProducts}/$id');
  final map = res.mapData;
  if (map != null && map.isNotEmpty) return map;
  final list = await ref.read(productsProvider.future);
  for (final p in list) {
    if ('${p['id']}' == id) return p;
  }
  return {};
});

final legacyCartProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final user = ref.watch(authStateProvider).user;
  if (user == null) return const [];
  final res = await ref.read(apiClientProvider).get('${ApiEndpoints.getCart}/${user.id}', auth: true);
  return res.listData;
});

final legacyOrdersProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final user = ref.watch(authStateProvider).user;
  if (user == null) return const [];
  final res = await ref.read(apiClientProvider).get(
        ApiEndpoints.getOrdersItem,
        query: {'user_id': '${user.id}'},
        auth: true,
      );
  final list = res.listData;
  if (list.isNotEmpty) return list;
  final fallback = await ref.read(apiClientProvider).get('${ApiEndpoints.getOrdersItem}/user/${user.id}', auth: true);
  return fallback.listData;
});

final legacyOrderDetailProvider =
    FutureProvider.family<Map<String, dynamic>, String>((ref, id) async {
  final res = await ref.read(apiClientProvider).get('${ApiEndpoints.getOrdersItem}/$id', auth: true);
  return res.mapData ?? {};
});

Future<void> _addProductToCart(WidgetRef ref, BuildContext context, Map<String, dynamic> product) async {
  final user = ref.read(authStateProvider).user;
  if (user == null) {
    context.push('${RoutePaths.login}?redirect=${Uri.encodeComponent(RoutePaths.products)}');
    return;
  }
  final price = entityPrice(product);
  final res = await ref.read(apiClientProvider).post(
        ApiEndpoints.addCart,
        auth: true,
        data: {
          'user_id': user.id,
          'product_id': product['id'],
          'price': price,
          'total_price': price,
          'mrp': product['mrp'] ?? price,
          'tax': product['tax'] ?? 0,
          'qty': 1,
          'qty_text': product['qty_text'] ?? '',
          'lab_test_id': null,
        },
      );
  if (!context.mounted) return;
  if (!res.isSuccessful && res.response != 200) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res.message ?? 'Could not add to cart')));
    return;
  }
  ref.invalidate(legacyCartProvider);
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: const Text('Added to cart'),
      action: SnackBarAction(label: 'View', onPressed: () => context.push(RoutePaths.cart)),
    ),
  );
}

final class LegacyProductsScreen extends ConsumerWidget {
  const LegacyProductsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final products = ref.watch(productsProvider);
    final cats = ref.watch(productCategoriesProvider);
    return MedislashScaffold(
      title: 'Products',
      actions: [
        IconButton(
          icon: const Icon(Icons.shopping_cart_outlined),
          onPressed: () => context.push(RoutePaths.cart),
        ),
      ],
      body: products.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(message: e.toString(), onRetry: () => ref.invalidate(productsProvider)),
        data: (items) {
          final categories = cats.valueOrNull ?? const <Map<String, dynamic>>[];
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(productsProvider);
              ref.invalidate(productCategoriesProvider);
            },
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                if (categories.isNotEmpty) ...[
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: Text('Categories', style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                  SizedBox(
                    height: 92,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: categories.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (_, i) {
                        final c = categories[i];
                        return SizedBox(
                          width: 76,
                          child: Column(
                            children: [
                              CircleAvatar(
                                radius: 26,
                                backgroundColor: AppColors.primaryBlue.withValues(alpha: 0.1),
                                backgroundImage: entityImageUrl(c).isEmpty ? null : NetworkImage(entityImageUrl(c)),
                                child: entityImageUrl(c).isEmpty ? const Icon(Icons.category_outlined) : null,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                entityTitle(c),
                                maxLines: 2,
                                textAlign: TextAlign.center,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
                if (items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: EmptyStateView(title: 'No products available'),
                  )
                else
                  for (final p in items)
                    EntityListTile(
                      title: entityTitle(p),
                      subtitle: '₹${entityPrice(p).toStringAsFixed(0)}',
                      imageUrl: entityImageUrl(p),
                      onTap: () => context.push(
                        '/product/${Uri.encodeComponent(entityTitle(p))}/${p['id']}',
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.add_shopping_cart_outlined),
                        onPressed: () => _addProductToCart(ref, context, p),
                      ),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }
}

final class LegacyProductDetailScreen extends ConsumerWidget {
  const LegacyProductDetailScreen({super.key, required this.productId});
  final String productId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(productDetailProvider(productId));
    return detail.when(
      loading: () => const MedislashScaffold(title: 'Product', body: LoadingView()),
      error: (e, _) => MedislashScaffold(title: 'Product', body: ErrorStateView(message: e.toString())),
      data: (product) {
        final desc = (product['description'] ?? product['details'] ?? '').toString();
        return MedislashScaffold(
          title: entityTitle(product),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (entityImageUrl(product).isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: NetworkMediaImage(
                      url: entityImageUrl(product),
                      fit: BoxFit.cover,
                      placeholderIcon: Icons.shopping_bag_outlined,
                    ),
                  ),
                ),
              const SizedBox(height: 14),
              Text(entityTitle(product), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text('₹${entityPrice(product).toStringAsFixed(0)}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.primaryBlue)),
              if (desc.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(desc.replaceAll(RegExp(r'<[^>]*>'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim()),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => _addProductToCart(ref, context, product),
                child: const Text('Add to cart'),
              ),
            ],
          ),
        );
      },
    );
  }
}

final class LegacyCartScreen extends ConsumerStatefulWidget {
  const LegacyCartScreen({super.key});

  @override
  ConsumerState<LegacyCartScreen> createState() => _LegacyCartScreenState();
}

final class _LegacyCartScreenState extends ConsumerState<LegacyCartScreen> {
  bool _ordering = false;

  Future<void> _remove(dynamic id) async {
    final res = await ref.read(apiClientProvider).post(ApiEndpoints.deleteCart, auth: true, data: {'id': id});
    if (!mounted) return;
    if (!res.isSuccessful && res.response != 200) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res.message ?? 'Could not remove')));
      return;
    }
    ref.invalidate(legacyCartProvider);
  }

  Future<void> _placeOrder(List<Map<String, dynamic>> items) async {
    final user = ref.read(authStateProvider).user;
    if (user == null) {
      context.push('${RoutePaths.login}?redirect=${Uri.encodeComponent(RoutePaths.cart)}');
      return;
    }
    final total = items.fold<double>(0, (sum, e) => sum + (double.tryParse('${e['total_price'] ?? e['price'] ?? 0}') ?? 0));
    setState(() => _ordering = true);
    try {
      final res = await ref.read(apiClientProvider).post(
            ApiEndpoints.addCartOrder,
            auth: true,
            data: {
              'user_id': user.id,
              'total_amount': total,
              'payment_status': 'pending',
              'payment_method': 'cod',
              'items': items.map((e) => e['id']).toList(),
            },
          );
      if (!mounted) return;
      if (!res.isSuccessful && res.response != 200) {
        throw ApiException(res.message ?? 'Could not place order');
      }
      ref.invalidate(legacyCartProvider);
      ref.invalidate(legacyOrdersProvider);
      final orderId = res.createdId;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Order placed')));
      if (orderId != null && orderId.isNotEmpty) {
        context.go('/order/$orderId');
      } else {
        context.go(RoutePaths.orders);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _ordering = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authStateProvider);
    if (!auth.isLoggedIn) {
      return MedislashScaffold(
        title: 'Cart',
        body: EmptyStateView(
          title: 'Login required',
          actionLabel: 'Login',
          onAction: () => context.push('${RoutePaths.login}?redirect=${Uri.encodeComponent(RoutePaths.cart)}'),
        ),
      );
    }
    final cart = ref.watch(legacyCartProvider);
    return MedislashScaffold(
      title: 'Cart',
      actions: [
        TextButton(onPressed: () => context.push(RoutePaths.orders), child: const Text('Orders')),
      ],
      body: cart.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(message: e.toString(), onRetry: () => ref.invalidate(legacyCartProvider)),
        data: (items) {
          if (items.isEmpty) {
            return EmptyStateView(
              title: 'Cart is empty',
              actionLabel: 'Browse products',
              onAction: () => context.push(RoutePaths.products),
            );
          }
          final total = items.fold<double>(
            0,
            (sum, e) => sum + (double.tryParse('${e['total_price'] ?? e['price'] ?? 0}') ?? 0),
          );
          return Column(
            children: [
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.only(bottom: 16),
                  itemCount: items.length,
                  itemBuilder: (_, i) {
                    final item = items[i];
                    final title = item['title']?.toString() ??
                        item['product_title']?.toString() ??
                        item['lab_test_name']?.toString() ??
                        'Item';
                    return EntityListTile(
                      title: title,
                      subtitle: 'Qty ${item['qty'] ?? 1} · ₹${item['total_price'] ?? item['price'] ?? 0}',
                      imageUrl: entityImageUrl(item),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _remove(item['id']),
                      ),
                    );
                  },
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Text('Total', style: TextStyle(fontWeight: FontWeight.w700)),
                          const Spacer(),
                          Text('₹${total.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _ordering ? null : () => _placeOrder(items),
                          child: _ordering
                              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Text('Place order'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

final class LegacyOrdersScreen extends ConsumerWidget {
  const LegacyOrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authStateProvider);
    if (!auth.isLoggedIn) {
      return MedislashScaffold(
        title: 'Orders',
        body: EmptyStateView(
          title: 'Login required',
          actionLabel: 'Login',
          onAction: () => context.push('${RoutePaths.login}?redirect=${Uri.encodeComponent(RoutePaths.orders)}'),
        ),
      );
    }
    final orders = ref.watch(legacyOrdersProvider);
    return MedislashScaffold(
      title: 'Orders',
      body: orders.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(message: e.toString(), onRetry: () => ref.invalidate(legacyOrdersProvider)),
        data: (items) {
          if (items.isEmpty) {
            return const EmptyStateView(title: 'No orders yet');
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(legacyOrdersProvider),
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 24),
              itemCount: items.length,
              itemBuilder: (_, i) {
                final o = items[i];
                return EntityListTile(
                  title: o['title']?.toString() ?? 'Order #${o['id']}',
                  subtitle: 'Order #${o['id']} · ${o['date'] ?? o['created_at'] ?? ''} · ₹${o['total_amount'] ?? o['total_price'] ?? ''}',
                  imageUrl: entityImageUrl(o),
                  onTap: () => context.push('/order/${o['id']}'),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

final class LegacyOrderDetailScreen extends ConsumerWidget {
  const LegacyOrderDetailScreen({super.key, required this.orderId});
  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(legacyOrderDetailProvider(orderId));
    return detail.when(
      loading: () => const MedislashScaffold(title: 'Order', body: LoadingView()),
      error: (e, _) => MedislashScaffold(title: 'Order', body: ErrorStateView(message: e.toString())),
      data: (order) {
        if (order.isEmpty) {
          return MedislashScaffold(title: 'Order', body: Center(child: Text('Order #$orderId')));
        }
        return MedislashScaffold(
          title: 'Order #$orderId',
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(order['title']?.toString() ?? 'Order', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text('Status: ${order['status'] ?? order['order_status'] ?? '—'}'),
              Text('Amount: ₹${order['total_amount'] ?? order['total_price'] ?? '—'}'),
              Text('Date: ${order['date'] ?? order['created_at'] ?? '—'}'),
              if ((order['qty'] ?? '').toString().isNotEmpty) Text('Qty: ${order['qty']}'),
              if ((order['address'] ?? '').toString().isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(order['address'].toString()),
              ],
            ],
          ),
        );
      },
    );
  }
}
