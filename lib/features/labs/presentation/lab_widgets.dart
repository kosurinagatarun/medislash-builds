import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:medislashapk/core/location/selected_city_provider.dart';
import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/cart/cart_providers.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/auth/presentation/login_dialog.dart';
import 'package:medislashapk/features/home/presentation/widgets/home_design.dart' show labPackagePercent;
import 'package:medislashapk/features/labs/data/diagnostic_centre_pricing.dart';
import 'package:medislashapk/features/labs/data/lab_catalog_logic.dart';
import 'package:medislashapk/features/labs/data/lab_offerings_logic.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/care_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds.dart';
import 'package:medislashapk/shared/widgets/network_media_image.dart';

export 'package:medislashapk/shared/widgets/design/care_widgets.dart';

const _codes = {'EDTA', 'HPLC', 'ELISA', 'CLIA', 'HBA'};

const _smallWords = {'OF', 'AND', 'THE', 'FOR', 'PRE', 'LOW', 'DAY', 'RED', 'NEW', 'PER', 'BY', 'IN', 'ON', 'TO'};

/// Test names often arrive in capitals; show them in sentence case, keeping short
/// codes (PPBS, LFT, D3) as they are. Display only.
String niceTestName(String raw) {
  final name = raw.trim().replaceAll(RegExp(r'\.+$'), '');
  if (name.isEmpty || name != name.toUpperCase()) return name;
  var depth = 0;
  final out = StringBuffer();
  for (final m in RegExp(r'[A-Z0-9]+|[^A-Z0-9]+').allMatches(name)) {
    final part = m[0]!;
    if (!RegExp(r'[A-Z0-9]').hasMatch(part)) {
      depth += '('.allMatches(part).length - ')'.allMatches(part).length;
      out.write(part);
      continue;
    }
    final keep = depth > 0 || _codes.contains(part) || RegExp(r'[0-9]').hasMatch(part) || (part.length <= 3 && !_smallWords.contains(part));
    out.write(keep ? part : part.toLowerCase());
  }
  final s = out.toString();
  return s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
}

/// Brand name of a centre, or the centre's own name.
String labTitle(Map<String, dynamic> c) {
  final org = labOrganisationName(c);
  return org.isEmpty ? labCentreName(c) : org;
}

/// Area line under the brand name.
String labArea(Map<String, dynamic> c) {
  final locality = c['locality'] is Map ? '${(c['locality'] as Map)['name'] ?? ''}'.trim() : '';
  final name = labCentreName(c).trim();
  if (labOrganisationName(c).isEmpty) return locality;
  final org = labOrganisationName(c);
  final short = name.startsWith('$org - ') ? name.substring(org.length + 3) : name;
  final repeatsBrand = short.toLowerCase().contains(org.split(' ').first.toLowerCase());
  if (short.isNotEmpty && short.toLowerCase() != 'lab' && !(repeatsBrand && locality.isNotEmpty)) return short;
  return locality;
}

double labPercent(Map<String, dynamic> c) => labPackagePercent(c);

/// One row per brand in turn, so the first screen shows every brand.
List<Map<String, dynamic>> interleaveLabs(List<Map<String, dynamic>> centres) {
  final groups = <String, List<Map<String, dynamic>>>{};
  for (final c in centres) {
    groups.putIfAbsent(labOrgId(c) ?? 'c${c['id']}', () => []).add(c);
  }
  bool promoted(Map<String, dynamic> c) => c['is_promoted'] == true || c['is_promoted'] == 1;
  final queues = groups.values.toList()
    ..sort((a, b) {
      final pa = a.any(promoted), pb = b.any(promoted);
      if (pa != pb) return pa ? -1 : 1;
      return labTitle(a.first).toLowerCase().compareTo(labTitle(b.first).toLowerCase());
    });
  final out = <Map<String, dynamic>>[];
  for (var i = 0; out.length < centres.length; i++) {
    for (final q in queues) {
      if (i < q.length) out.add(q[i]);
    }
  }
  return out;
}

/// [q] is the search that led here; the lab page opens with its tests filtered to it.
void openLabCentre(BuildContext context, Map<String, dynamic> c, {String q = ''}) =>
    context.push('/diagnostics/centres/${diagnosticCentreRouteSegment(c)}${q.trim().isEmpty ? '' : '?q=${Uri.encodeQueryComponent(q.trim())}'}');

/// Compact lab card: photo, name, area, package discount and arrow.
final class LabRowCard extends StatelessWidget {
  const LabRowCard({super.key, required this.centre, this.title, this.area, this.onTap});

  final Map<String, dynamic> centre;
  final String? title;
  final String? area;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final percent = labPercent(centre);
    final own = resolveMediaUrl('${centre['image'] ?? centre['profile_image'] ?? ''}');
    final image = own.isNotEmpty ? own : (labImageUrl(centre) ?? '');
    final line = area ?? labArea(centre);
    final visit = labVisitBookingOnly(centre);
    return DsCard(
      radius: 20,
      onTap: onTap ?? () => openLabCentre(context, centre),
      padding: const EdgeInsets.all(9),
      child: Row(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: 76,
            height: 76,
            color: own.isEmpty ? Colors.white : AppColors.surfaceSubtle,
            padding: EdgeInsets.all(own.isEmpty && image.isNotEmpty ? 7 : 0),
            child: NetworkMediaImage(
              url: image,
              fit: own.isEmpty ? BoxFit.contain : BoxFit.cover,
              placeholderIcon: Icons.science_outlined,
              backgroundColor: own.isEmpty && image.isNotEmpty ? Colors.white : AppColors.primaryTint,
              memCacheWidth: 230,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title ?? labTitle(centre), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textPrimary, fontSize: 14.5, fontWeight: FontWeight.w700)),
            if (line.isNotEmpty) PlaceLine(line),
            if (percent > 0) ...[
              const SizedBox(height: 6),
              SavingPill(percent: percent, text: 'off on packages'),
            ] else if (visit || labHomeCollection(centre)) ...[
              const SizedBox(height: 6),
              DsPill(labHomeCollection(centre) ? 'Home collection' : 'Visit booking', background: AppColors.surfaceSubtle, foreground: AppColors.textMuted),
            ],
          ]),
        ),
        const SizedBox(width: 8),
        const ArrowDot(),
        const SizedBox(width: 3),
      ]),
    );
  }
}

// ------------------------------------------------------------------ cart

CartItem labTestCartItem(Map<String, dynamic> t, Map<String, dynamic> centre, dynamic centreId) {
  final bp = getCentreTestBookingPrices(t);
  final dm = getCentreTestDiscountDisplayMeta(t);
  final testId = t['test_id'] ?? t['id'];
  return CartItem(
    id: testId,
    name: testDisplayName(t),
    price: bp.labVisitPrice,
    centreId: centreId,
    extra: {
      'is_package': false,
      'test_id': testId,
      'lab_price': bp.labVisitPrice,
      'home_collection_price': bp.homeCollectionPrice,
      'strike_lab_price': dm.strikeListLabVisit,
      'strike_home_price': dm.strikeListHome,
      'discount_badge_pct': dm.discountBadgePct,
      'diagnostic_centre_id': centreId,
      'labName': entityTitle(centre),
      'centre_name': entityTitle(centre),
    },
  );
}

CartItem labPackageCartItem(Map<String, dynamic> p, Map<String, dynamic> centre, dynamic centreId) {
  final pp = getCentrePackagePatientPrices(p);
  final dm = getCentrePackageDiscountDisplayMeta(p);
  final packageId = p['package_id'] ?? p['id'];
  return CartItem(
    id: packageId,
    name: packageDisplayName(p),
    price: pp.labVisit,
    centreId: centreId,
    extra: {
      'is_package': true,
      'package_id': packageId,
      'lab_price': pp.labVisit,
      'home_collection_price': pp.homeCollection,
      'strike_lab_price': dm.strikeListLabVisit,
      'strike_home_price': dm.strikeListHome,
      'discount_badge_pct': dm.discountBadgePct,
      'diagnostic_centre_id': centreId,
      'labName': entityTitle(centre),
      'centre_name': entityTitle(centre),
    },
  );
}

/// True when the diagnostics cart already holds this line.
bool inLabCart(List<CartItem> cart, {required dynamic id, bool isPackage = false, dynamic centreId}) => cart.any((e) =>
    (e.extra['is_package'] == true) == isPackage &&
    '${e.id}' == '$id' &&
    (centreId == null || cartItemCentreId(e).isEmpty || cartItemCentreId(e) == '$centreId'));

/// Asks for sign in, confirms when the cart belongs to another lab, then adds.
Future<void> addToLabCart(
  BuildContext context,
  WidgetRef ref, {
  required CartItem item,
  required String centreName,
  required String signupRedirect,
  bool appointmentOnly = false,
}) async {
  final ok = await ensureLoggedInDialog(context, ref, signupRedirect: signupRedirect);
  if (!ok || !context.mounted) return;
  if (ref.read(authStateProvider).user == null) return;
  final cart = ref.read(diagnosticsCartProvider.notifier);
  if (!cart.isSameCentre(item.centreId, labName: centreName)) {
    final held = ref.read(diagnosticsCartProvider);
    final heldLab = diagnosticsCartLabName(held);
    final count = held.fold<int>(0, (n, e) => n + e.quantity);
    final replace = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Replace cart items?'),
        content: Text('Your cart has $count item${count == 1 ? '' : 's'} from ${heldLab.isEmpty ? 'another lab' : heldLab}. One order covers one lab, so discard them and add this from $centreName?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Yes, start afresh')),
        ],
      ),
    );
    if (replace != true) return;
    await cart.replaceWith(item);
  } else {
    await cart.add(item);
  }
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(appointmentOnly ? 'Added to visit list' : 'Added to cart'), duration: const Duration(seconds: 2)));
}

/// Shown on a lab's pages when the cart holds another lab's tests: names that lab and links to its cart.
final class CartFromOtherLab extends ConsumerWidget {
  const CartFromOtherLab({super.key, required this.centreId, required this.labName});

  final dynamic centreId;
  final String labName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(diagnosticsCartProvider);
    if (cart.isEmpty) return const SizedBox.shrink();
    final key = '$centreId'.trim();
    final held = diagnosticsCartCentreId(cart);
    final heldName = diagnosticsCartLabName(cart);
    final same = held.isNotEmpty && key.isNotEmpty ? held == key : (heldName.isNotEmpty && heldName.toLowerCase() == labName.trim().toLowerCase());
    if (same) return const SizedBox.shrink();
    final count = cart.fold<int>(0, (n, e) => n + e.quantity);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DsCard(
        radius: 16,
        onTap: () => context.push(RoutePaths.diagnosticsCart),
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        child: Row(children: [
          Icon(Icons.shopping_cart_outlined, size: 20, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Your cart has $count item${count == 1 ? '' : 's'} from ${heldName.isEmpty ? 'another lab' : heldName}. Adding here replaces them.',
              style: TextStyle(color: AppColors.textPrimary, fontSize: 12.5, height: 1.35),
            ),
          ),
          TextButton(onPressed: () => context.push(RoutePaths.diagnosticsCart), child: const Text('View cart')),
        ]),
      ),
    );
  }
}

final labCartCountProvider = Provider<int>((ref) => ref.watch(diagnosticsCartProvider).fold(0, (sum, e) => sum + e.quantity));
