import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:medislashapk/core/location/selected_city_provider.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_icons.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/book/data/book_providers.dart';
import 'package:medislashapk/features/book/data/hospital_display_title.dart';
import 'package:medislashapk/features/book/data/hospital_place.dart';
import 'package:medislashapk/features/home/presentation/widgets/home_design.dart';
import 'package:medislashapk/features/labs/presentation/lab_widgets.dart' show labArea, labTitle;
import 'package:medislashapk/features/labs/presentation/labs_screens.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds.dart';
import 'package:medislashapk/shared/widgets/design/proto_icons.dart';
import 'package:medislashapk/shared/widgets/discovery_map_view.dart';
import 'package:medislashapk/shared/widgets/network_media_image.dart';

enum _Layer { hospitals, labs }

/// Set by "See them on the map" to open the Labs layer.
final mapShowLabsProvider = StateProvider<bool>((_) => false);

final class _Place {
  const _Place({required this.id, required this.title, required this.area, required this.image, required this.lat, required this.lng, required this.offer, required this.badge, required this.route});

  final String id, title, area, image, offer, badge, route;
  final double lat, lng;
}

List<_Place> _places(_Layer layer, List<Map<String, dynamic>> rows) {
  final out = <_Place>[];
  for (final row in rows) {
    final at = parseLatLng(row);
    // Centres without coordinates cannot be placed, so they are not shown.
    if (at == null) continue;
    if (layer == _Layer.hospitals) {
      final savings = hospitalSavings(row);
      final segment = clinicRouteSegment(row);
      final opd = savings.opd;
      out.add(_Place(
        id: 'h$segment',
        title: hospitalCardTitle(row),
        area: hospitalPlace(row),
        image: entityImageUrl(row),
        lat: at.$1,
        lng: at.$2,
        offer: opd > 0
            ? '${formatPercent(opd)}% off OPD'
            : savings.labs > 0
                ? '${formatPercent(savings.labs)}% off lab tests'
                : savings.admission > 0
                    ? '${formatPercent(savings.admission)}% off admission'
                    : '',
        badge: opd > 0 ? '${formatPercent(opd)}%' : '',
        route: '/hospital/${Uri.encodeComponent(hospitalBranchDisplayTitle(row))}/$segment',
      ));
    } else {
      final percent = labPackagePercent(row);
      final segment = diagnosticCentreRouteSegment(row);
      final own = entityImageUrl(row);
      out.add(_Place(
        id: 'l$segment',
        title: labTitle(row),
        area: labArea(row),
        image: own,
        lat: at.$1,
        lng: at.$2,
        offer: percent > 0 ? '${formatPercent(percent)}% off packages' : '',
        badge: percent > 0 ? '${formatPercent(percent)}%' : '',
        route: '/diagnostics/centres/$segment',
      ));
    }
  }
  // Places with a saving lead the card strip.
  out.sort((a, b) => (a.offer.isEmpty ? 1 : 0) - (b.offer.isEmpty ? 1 : 0));
  return out;
}

double _km(double aLat, double aLng, double bLat, double bLng) {
  final dLat = (aLat - bLat) * 110.9;
  final dLng = (aLng - bLng) * 111.3 * math.cos(aLat * math.pi / 180);
  return math.sqrt(dLat * dLat + dLng * dLng);
}

/// Full-screen map with a Hospitals / Labs switch and swipeable cards.
final class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

final class _MapScreenState extends ConsumerState<MapScreen> {
  var _layer = _Layer.hospitals;
  final _pages = PageController(viewportFraction: 0.86);
  final _focus = ValueNotifier<String?>(null);
  final _locate = ValueNotifier<int>(0);
  (double, double)? _user;

  @override
  void dispose() {
    _pages.dispose();
    _focus.dispose();
    _locate.dispose();
    super.dispose();
  }

  void _switch(_Layer layer) {
    if (layer == _layer) return;
    setState(() => _layer = layer);
    _focus.value = null;
    if (_pages.hasClients) _pages.jumpToPage(0);
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(mapShowLabsProvider)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(mapShowLabsProvider.notifier).state = false;
        _switch(_Layer.labs);
      });
    }
    final async = _layer == _Layer.hospitals ? ref.watch(clinicsProvider) : ref.watch(diagnosticCentresProvider);
    var places = _places(_layer, async.valueOrNull ?? const []);
    final user = _user;
    if (user != null) {
      places = [...places]..sort((a, b) => _km(user.$1, user.$2, a.lat, a.lng).compareTo(_km(user.$1, user.$2, b.lat, b.lng)));
    }
    final pins = [
      for (final p in places)
        MapPin(id: p.id, title: p.title, subtitle: p.area, lat: p.lat, lng: p.lng, label: p.badge, placeholderIcon: _layer == _Layer.labs ? Icons.science_outlined : Icons.local_hospital_outlined),
    ];
    final top = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: AppColors.listBackground,
      body: Stack(
        children: [
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, box) => DiscoveryMapView(
                // Reloads the web map when the theme changes.
                key: ValueKey('map-${AppColors.dark}'),
                pins: pins,
                nearbyZoom: 12,
                height: box.maxHeight,
                fullScreen: true,
                focus: _focus,
                locate: _locate,
                onUserLocation: (lat, lng) => setState(() => _user = (lat, lng)),
                onPinSelected: (id) {
                  final i = places.indexWhere((p) => p.id == id);
                  if (i < 0 || !_pages.hasClients) return;
                  // Scrolling across many cards would move the map once for each of them.
                  if ((i - (_pages.page ?? 0).round()).abs() > 1) {
                    _pages.jumpToPage(i);
                  } else {
                    _pages.animateToPage(i, duration: AppMotion.standard, curve: AppMotion.curve);
                  }
                },
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            top: top + 5,
            child: Column(
              children: [
                DsCard(
                  radius: 16,
                  onTap: () => context.push(RoutePaths.search),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                  child: Row(children: [
                    AcIcon(AcIcons.search, size: 18, color: AppColors.textMuted),
                    const SizedBox(width: 10),
                    Expanded(child: Text('Search area, hospital or lab', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textMuted, fontSize: 13.5, height: 1.45))),
                  ]),
                ),
                const SizedBox(height: 9),
                DsCard(
                  radius: 30,
                  padding: const EdgeInsets.all(4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _Toggle(label: 'Hospitals', icon: AppIcons.hospital, selected: _layer == _Layer.hospitals, onTap: () => _switch(_Layer.hospitals)),
                      _Toggle(label: 'Labs', icon: AppIcons.lab, selected: _layer == _Layer.labs, onTap: () => _switch(_Layer.labs)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            right: 16,
            bottom: 146,
            child: Semantics(
              button: true,
              label: 'Show my location',
              child: DsCard(
                radius: 999,
                onTap: () => _locate.value++,
                child: SizedBox(width: 46, height: 46, child: Icon(Icons.my_location_rounded, size: 21, color: AppColors.primary)),
              ),
            ),
          ),
          Positioned(
            left: 15,
            right: 0,
            bottom: 2,
            height: 154,
            child: async.isLoading && places.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : places.isEmpty
                    ? Center(
                        child: DsCard(
                          padding: const EdgeInsets.all(14),
                          onTap: () => ref.invalidate(_layer == _Layer.hospitals ? clinicsProvider : diagnosticCentresProvider),
                          child: Text(async.hasError ? 'Could not load places. Tap to retry.' : 'No places with a map location here yet.'),
                        ),
                      )
                    : Padding(
                        padding: const EdgeInsets.only(left: 15),
                        child: PageView.builder(
                        padEnds: false,
                        key: ValueKey(_layer),
                        controller: _pages,
                        itemCount: places.length,
                        onPageChanged: (i) => _focus.value = places[i].id,
                        itemBuilder: (context, i) => Padding(
                          padding: const EdgeInsets.fromLTRB(5, 4, 5, 14),
                          child: _PlaceCard(
                            place: places[i],
                            distance: user == null ? null : _km(user.$1, user.$2, places[i].lat, places[i].lng),
                            action: _layer == _Layer.hospitals ? 'View hospital' : 'View tests',
                          ),
                        ),
                      )),
          ),
        ],
      ),
    );
  }
}

final class _Toggle extends StatelessWidget {
  const _Toggle({required this.label, required this.icon, required this.selected, required this.onTap});

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? Colors.white : AppColors.textMuted;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Ink(
        decoration: ShapeDecoration(
          gradient: selected ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1E6CBB), Color(0xFF2C90D1)]) : null,
          shape: const StadiumBorder(),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: SizedBox(
            width: 110,
            height: 34,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                dsGlyph(icon, size: 16, color: color),
                const SizedBox(width: 6),
                Text(label, style: TextStyle(color: color, fontSize: 12.5, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final class _PlaceCard extends StatelessWidget {
  const _PlaceCard({required this.place, required this.distance, required this.action});

  final _Place place;
  final double? distance;
  final String action;

  @override
  Widget build(BuildContext context) {
    final line = [place.area, if (distance != null && distance! < 500) '${distance!.toStringAsFixed(1)} km'].where((e) => e.isNotEmpty).join(' · ');
    return DsCard(
      padding: const EdgeInsets.all(10),
      child: Column(
        children: [
          Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(width: 68, height: 68, child: NetworkMediaImage(url: place.image, fit: BoxFit.cover, placeholderIcon: Icons.apartment_outlined, memCacheWidth: 200)),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(place.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textPrimary, fontSize: 14.5, fontWeight: FontWeight.w700)),
                  Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
                  if (place.offer.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: DsPill(place.offer)),
                ],
              ),
            ),
          ]),
          const Spacer(),
          Row(children: [
            Expanded(
              flex: 121,
              child: FilledButton.tonalIcon(
                onPressed: () => launchUrl(Uri.parse('https://www.google.com/maps/dir/?api=1&destination=${place.lat},${place.lng}'), mode: LaunchMode.externalApplication),
                style: FilledButton.styleFrom(minimumSize: const Size(48, 38), padding: EdgeInsets.zero, backgroundColor: AppColors.surfaceSubtle, foregroundColor: AppColors.textPrimary, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13))),
                icon: AcIcon(AcIcons.pin, size: 15, color: AppColors.textPrimary),
                label: const Text('Directions', style: TextStyle(fontSize: 12.5)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 151,
              child: FilledButton(
                onPressed: () => context.push(place.route),
                style: FilledButton.styleFrom(minimumSize: const Size(48, 38), padding: EdgeInsets.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13))),
                child: Text(action, style: const TextStyle(fontSize: 12.5)),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}
