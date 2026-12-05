import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:medislashapk/core/location/selected_city_provider.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_icons.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/book/data/hospital_display_title.dart';
import 'package:medislashapk/features/labs/data/lab_catalog_logic.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds.dart';
import 'package:medislashapk/shared/widgets/network_media_image.dart';

const _art = 'assets/design';

String _grouped(int n) => n.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');

double _num(dynamic v) => double.tryParse(v?.toString() ?? '') ?? 0;

/// Largest value of [key] in [rows]; 0 when nothing is published.
double bestDiscount(List<Map<String, dynamic>> rows, String key) =>
    rows.fold(0, (best, r) => _num(r[key]) > best ? _num(r[key]) : best);

void _openHospital(BuildContext context, Map<String, dynamic> item) =>
    context.push('/hospital/${Uri.encodeComponent(hospitalBranchDisplayTitle(item))}/${clinicRouteSegment(item)}');

// ---------------------------------------------------------------- header

final class HomeHeader extends StatelessWidget {
  const HomeHeader({
    super.key,
    required this.greeting,
    required this.cityName,
    required this.onCity,
    required this.onSearch,
    required this.onProfile,
    this.onNotifications,
    this.unread = false,
    this.initials,
  });

  final String greeting;
  final String cityName;
  final VoidCallback onCity;
  final VoidCallback onSearch;
  final VoidCallback onProfile;
  final VoidCallback? onNotifications;
  final bool unread;
  final String? initials;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(AppSpacing.screen, MediaQuery.paddingOf(context).top + 4, AppSpacing.screen, 0),
      child: Column(
        children: [
          Row(
            children: [
              Image.asset('$_art/heart.png', width: 40, excludeFromSemantics: true),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(greeting, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                    Semantics(
                      button: true,
                      label: 'City $cityName, change',
                      excludeSemantics: true,
                      onTap: onCity,
                      child: InkWell(
                        onTap: onCity,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(cityName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: AppColors.textPrimary, fontSize: 16, fontWeight: FontWeight.w700)),
                            ),
                            Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: AppColors.textPrimary),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (onNotifications != null)
                IconButton(
                  tooltip: unread ? 'Notifications, unread' : 'Notifications',
                  onPressed: onNotifications,
                  style: IconButton.styleFrom(backgroundColor: AppColors.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  icon: Badge(isLabelVisible: unread, smallSize: 8, child: const Icon(AppIcons.notifications, size: 22)),
                ),
              const SizedBox(width: 6),
              Semantics(
                button: true,
                label: 'Profile',
                excludeSemantics: true,
                onTap: onProfile,
                child: InkWell(
                  onTap: onProfile,
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.surface, width: 2),
                      gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2479C4), Color(0xFF3FB58E)]),
                      boxShadow: const [BoxShadow(color: Color(0x4D1E5AA0), blurRadius: 12, spreadRadius: -5, offset: Offset(0, 8))],
                    ),
                    child: initials == null
                        ? const Icon(Icons.person_rounded, color: Colors.white)
                        : Text(initials!, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          DsCard(
            radius: 14,
            onTap: onSearch,
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
            child: Row(
              children: [
                Icon(AppIcons.search, size: 18, color: AppColors.textMuted),
                const SizedBox(width: 9),
                Expanded(child: Text('Doctors, hospitals, tests', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textMuted, fontSize: 13, height: 1.5))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- services mosaic

final class ServiceMosaic extends StatelessWidget {
  const ServiceMosaic({super.key, this.doctorCount, this.hospitalCount, this.labCount, this.city = ''});

  final int? doctorCount;
  final int? hospitalCount;
  final int? labCount;
  final String city;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 12, AppSpacing.screen, 0),
      child: MediaQuery(
        // Tiles have a fixed height; cap text growth so titles never clip.
        data: MediaQuery.of(context).copyWith(textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15)),
        child: Column(
          children: [
            SizedBox(
              height: 204,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _DoctorTile(line: doctorCount == null ? 'Find specialists' : '${_grouped(doctorCount!)} specialists', onTap: () => context.go(RoutePaths.doctors))),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _PhotoTile(
                            title: 'Lab tests',
                            line: labCount == null ? 'Home or at the centre' : '${_grouped(labCount!)} centres',
                            asset: '$_art/q_lab.webp',
                            scrim: const Color(0xFF0D6976),
                            arrow: const Color(0xFF0E6E7D),
                            onTap: () => context.go(RoutePaths.diagnostics),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: _PhotoTile(
                            title: 'Hospitals',
                            line: hospitalCount == null ? 'Compare savings' : '${_grouped(hospitalCount!)} in $city',
                            asset: '$_art/q_hos.webp',
                            scrim: const Color(0xFF0C3768),
                            arrow: const Color(0xFF0E3F73),
                            onTap: () => context.go(RoutePaths.hospitals),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(height: 92, child: _CareTile(onTap: () => context.push(RoutePaths.homeCare))),
          ],
        ),
      ),
    );
  }
}

final class _Tile extends StatelessWidget {
  const _Tile({required this.label, required this.onTap, required this.children, this.decoration});

  final String label;
  final VoidCallback onTap;
  final List<Widget> children;
  final Decoration? decoration;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            borderRadius: BorderRadius.all(Radius.circular(20)),
            boxShadow: [BoxShadow(color: Color(0x3D194682), blurRadius: 22, spreadRadius: -12, offset: Offset(0, 14))],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: DecoratedBox(
              decoration: decoration ?? const BoxDecoration(),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ...children,
                  Material(type: MaterialType.transparency, child: InkWell(onTap: onTap)),
                ],
              ),
            ),
          ),
        ),
      );
}

final class _DoctorTile extends StatelessWidget {
  const _DoctorTile({required this.line, required this.onTap});

  final String line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _Tile(
        label: 'Book doctor',
        onTap: onTap,
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFE6F4FF), Color(0xFFA9D6F8)]),
        ),
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 124,
            child: Image.asset('$_art/mo_doc.webp',
                fit: BoxFit.cover, alignment: Alignment.topCenter, color: const Color(0xFFC9E4FA), colorBlendMode: BlendMode.multiply),
          ),
          Positioned(
            left: 13,
            top: 12,
            right: 8,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Book\ndoctor',
                    style: TextStyle(color: Color(0xFF0D2F57), fontSize: 21, height: 1.1, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
                const SizedBox(height: 4),
                Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF2F5578), fontSize: 11, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          const Positioned(right: 9, bottom: 9, child: ArrowDot(size: 28, color: Color(0xFF1E75BD))),
        ],
      );
}

final class _PhotoTile extends StatelessWidget {
  const _PhotoTile({required this.title, required this.line, required this.asset, required this.scrim, required this.arrow, required this.onTap});

  final String title;
  final String line;
  final String asset;
  final Color scrim;
  final Color arrow;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _Tile(
        label: title,
        onTap: onTap,
        children: [
          Image.asset(asset, fit: BoxFit.cover),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomLeft,
                end: Alignment.topRight,
                stops: const [0, 0.42, 0.8],
                colors: [scrim.withValues(alpha: 0.97), scrim.withValues(alpha: 0.74), scrim.withValues(alpha: 0.06)],
              ),
            ),
          ),
          Positioned(
            left: 12,
            bottom: 9,
            right: 40,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, maxLines: 1, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
                Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 10.5)),
              ],
            ),
          ),
          Positioned(right: 9, bottom: 10, child: ArrowDot(size: 26, color: Colors.white, iconColor: arrow)),
        ],
      );
}

final class _CareTile extends StatelessWidget {
  const _CareTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _Tile(
        label: 'Home care, nursing and physio',
        onTap: onTap,
        decoration: const BoxDecoration(
          gradient: LinearGradient(colors: [Color(0xFF9FE0C4), Color(0xFFC9EFE0), Color(0xFFE3F4FB)]),
        ),
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: FractionallySizedBox(
              widthFactor: 0.62,
              heightFactor: 1,
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (r) => const LinearGradient(colors: [Colors.transparent, Colors.black], stops: [0, 0.38]).createShader(r),
                child: Image.asset('$_art/q_care.webp', fit: BoxFit.cover, alignment: const Alignment(0, -0.6)),
              ),
            ),
          ),
          const Positioned(
            left: 14,
            top: 0,
            bottom: 0,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Home care', style: TextStyle(color: Color(0xFF0B3A31), fontSize: 17, fontWeight: FontWeight.w800)),
                Text('Nursing and physio', style: TextStyle(color: Color(0xFF2A6355), fontSize: 11)),
              ],
            ),
          ),
          const Positioned(right: 10, bottom: 10, child: ArrowDot(size: 26, color: Color(0xFF1F8A66))),
        ],
      );
}

// ---------------------------------------------------------------- banner and offers

/// Swipeable banner with page dots: published banners first, then the three
/// design slides. The lab slide shows only a discount the city really publishes.
final class HomeBanners extends StatefulWidget {
  const HomeBanners({super.key, this.published = const [], this.packagePercent = 0, required this.cityName});

  final List<Map<String, dynamic>> published;
  final double packagePercent;
  final String cityName;

  @override
  State<HomeBanners> createState() => _HomeBannersState();
}

final class _HomeBannersState extends State<HomeBanners> {
  final _page = PageController();
  int _index = 0;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slides = <Widget>[
      for (final banner in widget.published.take(5))
        if (entityImageUrl(banner).isNotEmpty)
          ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: NetworkMediaImage(url: entityImageUrl(banner), fit: BoxFit.cover, backgroundColor: AppColors.surfaceSubtle, memCacheWidth: 1100),
          ),
      _Slide(
        kicker: 'Partner savings',
        title: 'Save on every consultation',
        button: 'Consult now',
        onTap: () => context.go(RoutePaths.doctors),
        art: Positioned(right: -14, bottom: 0, height: 139, child: Image.asset('$_art/hero.webp', fit: BoxFit.contain, excludeFromSemantics: true)),
      ),
      if (widget.packagePercent > 0)
        _Slide(
          kicker: 'Lab packages',
          title: 'Up to ${formatPercent(widget.packagePercent)}% off lab packages',
          button: 'View tests',
          onTap: () => context.go(RoutePaths.diagnostics),
          art: Positioned(
            right: 16,
            bottom: 25,
            width: 94,
            height: 94,
            child: ClipOval(child: Image.asset('$_art/chk.webp', fit: BoxFit.cover, excludeFromSemantics: true)),
          ),
        ),
      _Slide(
        kicker: 'Treatment made simple',
        title: 'Trusted specialists in ${widget.cityName}',
        button: 'Explore doctors',
        onTap: () => context.go(RoutePaths.doctors),
        wide: true,
      ),
    ];
    final scale = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        children: [
          SizedBox(
            height: 138 + (scale.scale(1) - 1) * 80,
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: scale),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen - 5),
                child: PageView(
                  controller: _page,
                  onPageChanged: (i) => setState(() => _index = i),
                  children: [for (final s in slides) Padding(padding: const EdgeInsets.symmetric(horizontal: 5), child: s)],
                ),
              ),
            ),
          ),
          const SizedBox(height: 9),
          Semantics(
            label: 'Banner ${_index + 1} of ${slides.length}',
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < slides.length; i++)
                  AnimatedContainer(
                    duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : AppMotion.standard,
                    width: i == _index ? 19 : 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 2.5),
                    decoration: BoxDecoration(
                      color: i == _index ? AppColors.primary : (AppColors.dark ? const Color(0xFF39435A) : const Color(0xFFD5DAE3)),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

final class _Slide extends StatelessWidget {
  const _Slide({required this.kicker, required this.title, required this.button, required this.onTap, this.art, this.wide = false});

  final String kicker;
  final String title;
  final String button;
  final VoidCallback onTap;
  final Widget? art;
  final bool wide;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: '$kicker. $title. $button',
        excludeSemantics: true,
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: DecoratedBox(
            decoration: const BoxDecoration(color: Color(0xFF2076BC), image: DecorationImage(image: AssetImage('$_art/gs_blue.webp'), fit: BoxFit.cover)),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (art != null) art!,
                Padding(
                  padding: EdgeInsets.fromLTRB(18, 16, wide ? 60 : 125, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(kicker, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 3),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: wide ? 250 : 196),
                        child: Text(title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 21, height: 1.12, fontWeight: FontWeight.w700, letterSpacing: -0.25)),
                      ),
                      const SizedBox(height: 9),
                      Container(
                        height: 33,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(21)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Text(button, style: const TextStyle(color: Color(0xFF14598F), fontSize: 12.5, fontWeight: FontWeight.w700)),
                          const SizedBox(width: 7),
                          const Icon(Icons.arrow_forward_rounded, size: 14, color: Color(0xFF14598F)),
                        ]),
                      ),
                    ],
                  ),
                ),
                Material(type: MaterialType.transparency, child: InkWell(onTap: onTap)),
              ],
            ),
          ),
        ),
      );
}

/// Offer cards point at a catalogue, never at one partner. The figure is the
/// best discount published for the selected city; a card without one is hidden.
final class HomeOffers extends StatelessWidget {
  const HomeOffers({super.key, required this.opdPercent, required this.packagePercent});

  final double opdPercent;
  final double packagePercent;

  @override
  Widget build(BuildContext context) {
    final cards = <Widget>[
      if (opdPercent > 0)
        _Offer(kicker: 'Hospitals', percent: opdPercent, what: 'OPD consultation', button: 'View hospitals', asset: '$_art/po1.webp', onTap: () => context.go(RoutePaths.hospitals)),
      if (packagePercent > 0)
        _Offer(kicker: 'Lab tests', percent: packagePercent, what: 'health packages', button: 'View labs', asset: '$_art/po2.webp', onTap: () => context.go(RoutePaths.diagnostics)),
    ];
    if (cards.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const DsSectionHeader('Offers'),
        SizedBox(
          height: 174,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
            itemCount: cards.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) => cards[i],
          ),
        ),
      ],
    );
  }
}

final class _Offer extends StatelessWidget {
  const _Offer({required this.kicker, required this.percent, required this.what, required this.button, required this.asset, required this.onTap});

  final String kicker;
  final double percent;
  final String what;
  final String button;
  final String asset;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: '$kicker, up to ${formatPercent(percent)} percent off $what. $button',
        excludeSemantics: true,
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: SizedBox(
            width: 304,
            child: Stack(
              fit: StackFit.expand,
              children: [
                const ColoredBox(color: AppColors.navy),
                Align(alignment: Alignment.centerRight, child: Image.asset(asset, width: 237, height: 181, fit: BoxFit.cover)),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      stops: [0.27, 0.46, 0.72, 0.9],
                      colors: [Color(0xFF0A2747), Color(0xDB0A2747), Color(0x330A2747), Color(0x000A2747)],
                    ),
                  ),
                ),
                MediaQuery(
                  data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(17, 14, 90, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(kicker, style: const TextStyle(color: Color(0xFFBFD9F4), fontSize: 11.5, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 7),
                        const Text('Up to', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                        Text.rich(TextSpan(children: [
                          TextSpan(text: formatPercent(percent), style: const TextStyle(fontSize: 36, height: 1.05, fontWeight: FontWeight.w700, letterSpacing: -1.6)),
                          const TextSpan(text: '% off', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                        ]), style: const TextStyle(color: Colors.white)),
                        Text(what, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12.5)),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(30)),
                          child: Text(button, style: const TextStyle(color: AppColors.navy, fontSize: 12, fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ),
                  ),
                ),
                Material(type: MaterialType.transparency, child: InkWell(onTap: onTap)),
              ],
            ),
          ),
        ),
      );
}

// ---------------------------------------------------------------- symptoms and care

final class SymptomTiles extends StatelessWidget {
  const SymptomTiles({super.key, required this.departments});

  final List<Map<String, dynamic>> departments;

  static const _items = <(String, String, String)>[
    ('Knee pain', 'art_ortho', 'ortho'),
    ('Heart', 'art_heart', 'cardiology'),
    ('Child', 'art_child', 'pediatric'),
    ('Tooth', 'art_tooth', 'dental'),
    ('Ear, nose', 'art_ear', 'ent'),
    ('Skin', 'art_skin', 'dermatology'),
    ('Eyes', 'art_eye', 'ophthalmology'),
    ('Breathing', 'art_lungs', 'pulmonology'),
  ];

  void _open(BuildContext context, String needle) {
    for (final d in departments) {
      final title = (d['title'] ?? d['name'] ?? '').toString().toLowerCase();
      final hit = needle == 'ent' ? title == 'ent' : title.startsWith(needle) || (needle == 'pediatric' && title.startsWith('paediatric'));
      if (hit) {
        context.push('/department/${departmentRouteSegment(d)}');
        return;
      }
    }
    context.push(RoutePaths.departments);
  }

  @override
  Widget build(BuildContext context) => Column(
        children: [
          DsSectionHeader('What’s bothering you?', subtitle: 'Tap one to find a doctor', actionLabel: 'All departments', onAction: () => context.push(RoutePaths.departments)),
          ArtTileGrid(tiles: [for (final i in _items) ArtTile(asset: '$_art/${i.$2}.webp', label: i.$1, onTap: () => _open(context, i.$3))]),
        ],
      );
}

final class MoreCare extends StatelessWidget {
  const MoreCare({super.key});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const DsSectionHeader('More care'),
          ArtTileGrid(tiles: [
            ArtTile(asset: '$_art/art_mom.webp', label: 'Home care', onTap: () => context.push(RoutePaths.homeCare)),
            ArtTile(asset: '$_art/art_med.webp', label: 'Second opinion', onTap: () => context.push(RoutePaths.secondOpinion)),
            ArtTile(asset: '$_art/art_psy.webp', label: 'Ask a specialist', onTap: () => context.push(RoutePaths.askSpecialist)),
            ArtTile(asset: '$_art/art_gp.webp', label: 'Compare doctors', onTap: () => context.push(RoutePaths.compareDoctors)),
          ]),
        ],
      );
}

// ---------------------------------------------------------------- hospitals, partners, doctors, labs

final class TopHospitals extends StatelessWidget {
  const TopHospitals({super.key, required this.title, required this.items, this.onViewAll, this.partners = const []});

  final VoidCallback? onViewAll;

  /// Partner marks, used on the card in place of the wide organisation banner.
  final List<Map<String, dynamic>> partners;

  final String title;
  final List<Map<String, dynamic>> items;

  String _partnerLogo(Map<String, dynamic> hospital) {
    final organisation = hospital['organisation_name']?.toString().trim().toLowerCase() ?? '';
    if (organisation.isEmpty) return '';
    for (final p in partners) {
      if (p['name']?.toString().trim().toLowerCase() == organisation) return entityImageUrl(p);
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final scale = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2).scale(1);
    return Column(
      children: [
        DsSectionHeader(title, actionLabel: 'View all', onAction: onViewAll ?? () => context.go(RoutePaths.hospitals)),
        SizedBox(
          height: 338 + (scale - 1) * 120,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 2, AppSpacing.screen, 16),
              itemCount: items.length.clamp(0, 8),
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, i) => _HospitalCard(item: items[i], partnerLogo: _partnerLogo(items[i])),
            ),
          ),
        ),
      ],
    );
  }
}

final class _HospitalCard extends StatelessWidget {
  const _HospitalCard({required this.item, this.partnerLogo = ''});

  final Map<String, dynamic> item;
  final String partnerLogo;

  @override
  Widget build(BuildContext context) {
    final tiers = hospitalSavingsTiers(item);
    final opd = tiers.where((t) => t.id == 'consultation').fold<double>(0, (_, t) => t.pct);
    final others = tiers.where((t) => t.id != 'consultation').toList();
    final logo = partnerLogo.isNotEmpty ? partnerLogo : organisationLogoUrl(item);
    final nabh = const ['1', 'true', 'accredited'].contains('${item['nabh_status']}'.toLowerCase());
    final full = hospitalBranchDisplayTitle(item);
    final org = item['organisation_name']?.toString().trim() ?? '';
    final split = full.indexOf(' - ');
    final title = org.isNotEmpty ? org : (split > 0 ? full.substring(0, split) : full);
    final area = split > 0 ? full.substring(split + 3) : (hospitalAreaLine(item) ?? item['city_title']?.toString() ?? '');
    return SizedBox(
      width: 266,
      child: DsCard(
        onTap: () => _openHospital(context, item),
        padding: const EdgeInsets.fromLTRB(7, 7, 7, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 148,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    bottom: 8,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(17),
                      child: NetworkMediaImage(url: entityImageUrl(item), fit: BoxFit.cover, placeholderIcon: Icons.apartment_outlined, memCacheWidth: 700),
                    ),
                  ),
                  if (nabh) const Positioned(right: 9, top: 9, child: _Nabh()),
                  if (logo.isNotEmpty)
                    Positioned(
                      left: 9,
                      bottom: -10,
                      child: Container(
                        width: 66,
                        height: 42,
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(13), boxShadow: AppShadows.soft),
                        child: NetworkMediaImage(url: logo, fit: BoxFit.contain, placeholderIcon: Icons.apartment_outlined, backgroundColor: Colors.white),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 14, 8, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textPrimary, fontSize: 16.5, fontWeight: FontWeight.w700, letterSpacing: -0.35)),
                    const SizedBox(height: 2),
                    _Place(area),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 24,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        physics: const NeverScrollableScrollPhysics(),
                        children: [
                          for (final t in others)
                            Padding(
                              padding: const EdgeInsets.only(right: 5),
                              child: DsPill('${t.id == 'ipd' ? 'Admission' : t.label} ${formatPercent(t.pct)}% off', background: AppColors.surfaceSubtle, foreground: AppColors.textMuted),
                            ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Divider(color: AppColors.border),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        if (opd > 0) ...[
                          Text('${formatPercent(opd)}%', style: TextStyle(color: AppColors.success, fontSize: 29, height: 1, fontWeight: FontWeight.w800, letterSpacing: -1.6)),
                          const SizedBox(width: 6),
                          Text('off\nOPD', style: TextStyle(color: AppColors.textPrimary, fontSize: 11, height: 1.2, fontWeight: FontWeight.w600)),
                        ] else
                          Text('View hospital', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                        const Spacer(),
                        const ArrowDot(size: 35),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class _Nabh extends StatelessWidget {
  const _Nabh();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
        child: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.verified_user_outlined, size: 12, color: Color(0xFF17674A)),
          SizedBox(width: 4),
          Text('NABH', style: TextStyle(color: Color(0xFF17674A), fontSize: 11, height: 1.3, fontWeight: FontWeight.w700)),
        ]),
      );
}

/// Area or branch name with its pin.
final class _Place extends StatelessWidget {
  const _Place(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Row(children: [
        Icon(Icons.location_on_outlined, size: 13, color: AppColors.textMuted),
        const SizedBox(width: 4),
        Expanded(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textMuted, fontSize: 12))),
      ]);
}

final class PartnerLogos extends StatelessWidget {
  const PartnerLogos({super.key, required this.partners, required this.onTap});

  final List<Map<String, dynamic>> partners;
  final void Function(Map<String, dynamic>) onTap;

  @override
  Widget build(BuildContext context) {
    final shown = [for (final p in partners) if (entityImageUrl(p).isNotEmpty) p];
    if (shown.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        const DsSectionHeader('Our partners', subtitle: 'Hospitals and care brands'),
        SizedBox(
          height: 68,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 2, AppSpacing.screen, 12),
            itemCount: shown.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, i) => Semantics(
              button: true,
              label: (shown[i]['name'] ?? 'Partner').toString(),
              child: DecoratedBox(
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(13), boxShadow: AppShadows.soft),
                child: Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(13),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onTap(shown[i]),
                    child: SizedBox(
                      width: 108,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                        child: NetworkMediaImage(url: entityImageUrl(shown[i]), fit: BoxFit.contain, backgroundColor: Colors.white, memCacheWidth: 300),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

final class TopDoctors extends StatelessWidget {
  const TopDoctors({super.key, required this.doctors, this.cityName = '', this.title});

  final List<Map<String, dynamic>> doctors;
  final String cityName;

  /// Set when the rail sits inside another page: that heading, no side margin.
  final String? title;

  @override
  Widget build(BuildContext context) {
    if (doctors.isEmpty) return const SizedBox.shrink();
    final scale = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2).scale(1);
    return Column(
      children: [
        if (title == null)
          DsSectionHeader('Top doctors', subtitle: 'Specialists in $cityName', actionLabel: 'View all', onAction: () => context.go(RoutePaths.doctors))
        else
          Padding(
            padding: const EdgeInsets.only(top: 18, bottom: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Semantics(header: true, child: Text(title!, style: TextStyle(color: AppColors.textPrimary, fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: -0.25))),
            ),
          ),
        SizedBox(
          height: 255 + (scale - 1) * 90,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.fromLTRB(title == null ? AppSpacing.screen : 0, 2, title == null ? AppSpacing.screen : 22, 16),
              itemCount: doctors.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, i) => _DoctorCard(doctor: doctors[i]),
            ),
          ),
        ),
      ],
    );
  }
}

final class _DoctorCard extends StatelessWidget {
  const _DoctorCard({required this.doctor});

  final Map<String, dynamic> doctor;

  @override
  Widget build(BuildContext context) {
    final name = [doctor['f_name'], doctor['l_name']].where((e) => (e?.toString().trim() ?? '').isNotEmpty).join(' ');
    final department = doctor['department_name']?.toString() ?? '';
    final years = int.tryParse('${doctor['ex_year']}') ?? 0;
    final fee = _num(doctor['opd_fee']);
    final discount = _num(doctor['opd_discount_percent']);
    final price = discount > 0 ? fee * (100 - discount) / 100 : fee;
    return SizedBox(
      width: 164,
      child: DsCard(
        onTap: () => context.push('/doctor/${doctorRouteSegment(doctor)}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
              child: SizedBox(
                height: 141,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _DoctorStage(url: entityImageUrl(doctor)),
                      if (discount > 0 && fee > 0)
                        Positioned(left: 7, bottom: 7, child: DsPill('${discount.round()}% off', background: Colors.white, foreground: const Color(0xFF157352))),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 9, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textPrimary, fontSize: 13.5, fontWeight: FontWeight.w700)),
                    Text([department, if (years > 0) '$years yrs'].where((e) => e.isNotEmpty).join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textMuted, fontSize: 10.5)),
                    const Spacer(),
                    Divider(color: AppColors.border),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: fee <= 0
                              ? Text('Fee as per hospital', maxLines: 2, style: TextStyle(color: AppColors.textMuted, fontSize: 11))
                              : Text.rich(
                                  TextSpan(children: [
                                    TextSpan(text: '₹${price.round()}', style: TextStyle(color: AppColors.textPrimary, fontSize: 19, fontWeight: FontWeight.w800, letterSpacing: -0.6)),
                                    if (discount > 0) TextSpan(text: ' ₹${fee.round()}', style: TextStyle(color: AppColors.textMuted, fontSize: 11, decoration: TextDecoration.lineThrough)),
                                  ]),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                        ),
                        const ArrowDot(size: 29),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pale blue stage behind a doctor. The photo is multiplied onto it, so a white
/// studio background reads as a cut-out and a transparent one is a true cut-out.
final class _DoctorStage extends StatelessWidget {
  const _DoctorStage({required this.url});

  final String url;

  static const _light = [Color(0xFFEEF6FD), Color(0xFFDCEBF9)];

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: AppColors.dark ? [AppColors.primaryTint, AppColors.primaryTint] : _light),
        ),
        child: url.isEmpty
            ? Icon(Icons.person_outline, size: 46, color: AppColors.primary)
            : CachedNetworkImage(
                imageUrl: url,
                memCacheWidth: 460,
                fadeInDuration: Duration.zero,
                imageBuilder: (_, image) {
                  final photo = DecoratedBox(decoration: BoxDecoration(image: DecorationImage(image: image, fit: BoxFit.cover, alignment: Alignment.topCenter)));
                  if (AppColors.dark) return photo;
                  return ShaderMask(
                    blendMode: BlendMode.modulate,
                    shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: _light).createShader(r),
                    child: photo,
                  );
                },
                errorWidget: (_, _, _) => Icon(Icons.person_outline, size: 46, color: AppColors.primary),
              ),
      );
}

/// Package headline discount published for a diagnostic centre.
double labPackagePercent(Map<String, dynamic> lab) =>
    _num(lab['packages_headline_discount_pct'] ?? (lab['organisation'] is Map ? lab['organisation']['packages_headline_discount_pct'] : null));

final class HomeLabs extends StatelessWidget {
  const HomeLabs({super.key, required this.labs});

  final List<Map<String, dynamic>> labs;

  @override
  Widget build(BuildContext context) {
    if (labs.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        DsSectionHeader('Diagnostic labs', actionLabel: 'View all', onAction: () => context.go(RoutePaths.diagnostics)),
        for (final lab in diversifyLabsByOrganisation(labs, limit: 4))
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, 10),
            child: _LabCard(lab: lab),
          ),
      ],
    );
  }
}

final class _LabCard extends StatelessWidget {
  const _LabCard({required this.lab});

  final Map<String, dynamic> lab;

  @override
  Widget build(BuildContext context) {
    final percent = labPackagePercent(lab);
    final organisation = labOrganisationName(lab);
    final branch = labCentreName(lab).trim();
    return DsCard(
      radius: 20,
      onTap: () => context.push('/diagnostics/centres/${diagnosticCentreRouteSegment(lab)}'),
      padding: const EdgeInsets.all(9),
      child: Row(
        children: [
          _LabThumb(url: entityImageUrl(lab)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(organisation.isEmpty ? branch : organisation, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textPrimary, fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: -0.35)),
                if (branch.isNotEmpty && organisation.isNotEmpty) ...[const SizedBox(height: 1), _Place(branch)],
                if (percent > 0) ...[
                  const SizedBox(height: 7),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(color: AppColors.secondaryTint, borderRadius: BorderRadius.circular(20)),
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(text: '${formatPercent(percent)}%', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, letterSpacing: -0.3)),
                        const TextSpan(text: ' off on packages'),
                      ]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AppColors.success, fontSize: 11.5, height: 1.35, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          const ArrowDot(size: 28),
          const SizedBox(width: 3),
        ],
      ),
    );
  }
}

/// Centre photo, or the whole logo on white when the picture is a wide logo.
final class _LabThumb extends StatefulWidget {
  const _LabThumb({required this.url});

  final String url;

  @override
  State<_LabThumb> createState() => _LabThumbState();
}

final class _LabThumbState extends State<_LabThumb> {
  ImageStream? _stream;
  late final ImageStreamListener _listener = ImageStreamListener(
    (info, _) {
      // Photos are 4:3 or 16:9; anything much wider is a wordmark.
      final wide = info.image.width > info.image.height * 2.2;
      info.dispose();
      if (mounted && wide != _logo) setState(() => _logo = wide);
    },
    onError: (_, _) {},
  );
  bool _logo = false;

  @override
  void initState() {
    super.initState();
    if (widget.url.isEmpty || isNetworkSvgUrl(widget.url)) {
      _logo = widget.url.isNotEmpty;
    } else {
      _stream = CachedNetworkImageProvider(widget.url, maxWidth: 400).resolve(ImageConfiguration.empty)..addListener(_listener);
    }
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
        width: 77,
        height: 77,
        padding: _logo ? const EdgeInsets.all(6) : EdgeInsets.zero,
        decoration: BoxDecoration(color: _logo ? Colors.white : null, borderRadius: BorderRadius.circular(14)),
        foregroundDecoration: _logo ? BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFEEF0F6))) : null,
        clipBehavior: Clip.antiAlias,
        child: NetworkMediaImage(
          url: widget.url,
          fit: _logo ? BoxFit.contain : BoxFit.cover,
          backgroundColor: _logo ? Colors.white : null,
          placeholderIcon: Icons.science_outlined,
          memCacheWidth: 400,
        ),
      );
}

// ---------------------------------------------------------------- visit, ambulance, stories, help

final class VisitBar extends StatelessWidget {
  const VisitBar({super.key, required this.when, required this.who, required this.onTap});

  final String when;
  final String who;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 12, AppSpacing.screen, 0),
        child: DsCard(
          radius: 16,
          onTap: onTap,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(color: AppColors.secondary, shape: BoxShape.circle)),
              const SizedBox(width: 9),
              Expanded(
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: when, style: const TextStyle(fontWeight: FontWeight.w700)),
                    TextSpan(text: ' · $who'),
                  ]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.textPrimary, fontSize: 12.5),
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.textMuted),
            ],
          ),
        ),
      );
}

final class AmbulanceCard extends StatelessWidget {
  const AmbulanceCard({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 6, AppSpacing.screen, 0),
        child: DsCard(
          radius: 16,
          onTap: () => context.push(RoutePaths.ambulance),
          padding: const EdgeInsets.fromLTRB(17, 4, 6, 4),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Need an ambulance?', style: TextStyle(color: AppColors.dark ? AppColors.error : const Color(0xFF8E1B14), fontSize: 16, fontWeight: FontWeight.w700)),
                    Text('Request emergency support', style: TextStyle(color: AppColors.dark ? AppColors.textMuted : const Color(0xFFA8433C), fontSize: 12.5)),
                  ],
                ),
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Image.asset('$_art/amb.webp', width: 100, height: 88, fit: BoxFit.cover, excludeFromSemantics: true),
              ),
            ],
          ),
        ),
      );
}

final class PatientStories extends StatelessWidget {
  const PatientStories({super.key, required this.items});

  final List<Map<String, dynamic>> items;

  @override
  Widget build(BuildContext context) {
    final videos = [for (final t in items) if ((t['thumbnail_url']?.toString() ?? '').isNotEmpty && (t['video_url']?.toString() ?? '').isNotEmpty) t];
    if (videos.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        const DsSectionHeader('What patients say'),
        SizedBox(
          height: 108,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
            itemCount: videos.length.clamp(0, 6),
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, i) => Semantics(
              button: true,
              label: 'Play patient story ${i + 1}',
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: SizedBox(
                  width: 175,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      const ColoredBox(color: Color(0xFF0D1220)),
                      Opacity(opacity: 0.88, child: NetworkMediaImage(url: videos[i]['thumbnail_url'].toString(), fit: BoxFit.cover, memCacheWidth: 480)),
                      const Center(child: CircleAvatar(radius: 19, backgroundColor: Colors.white, child: Icon(Icons.play_arrow_rounded, size: 22, color: Color(0xFF1C2740)))),
                      const Positioned(
                        left: 10,
                        bottom: 7,
                        child: ExcludeSemantics(
                          child: Text('Patient story',
                              textScaler: TextScaler.noScaling,
                              style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700, shadows: [Shadow(color: Colors.black, blurRadius: 6, offset: Offset(0, 1))])),
                        ),
                      ),
                      Material(
                        type: MaterialType.transparency,
                        child: InkWell(onTap: () => launchUrl(Uri.parse(videos[i]['video_url'].toString()), mode: LaunchMode.externalApplication)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

final class HelpCard extends StatelessWidget {
  const HelpCard({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 18, AppSpacing.screen, 4),
        child: Material(
          color: AppColors.surfaceSubtle,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => context.push(RoutePaths.contactUs),
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Column(
                children: [
                  Text('Need help?', style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700)),
                  Text('Talk to the MediSlash team', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                ],
              ),
            ),
          ),
        ),
      );
}
