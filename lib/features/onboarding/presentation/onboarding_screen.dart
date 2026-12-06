import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:medislashapk/core/routing/pending_link.dart';
import 'package:medislashapk/core/routing/app_router.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/features/onboarding/data/intro_content.dart';
import 'package:medislashapk/features/onboarding/data/onboarding_providers.dart';

const _art = 'assets/design';

/// First-launch welcome: three pages on the blue-teal grain (design v1.0).
final class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

final class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pages = PageController();
  int _index = 0;

  /// Built in: shown until staff change a page in the portal, and whenever the server cannot be reached.
  static const _defaults = <_Page>[
    _Page(
      title: 'Better care,\nat a better price',
      body: 'Consult trusted doctors in Hyderabad with MediSlash savings.',
      button: 'Get started',
      image: '$_art/hero.webp',
      cutOut: true,
      cards: [
        _Chip(left: 16, top: 210, icon: Icons.account_balance_wallet_outlined, title: '75% off OPD', line: 'Srikara Hospitals'),
        _Chip(right: 14, top: 308, icon: Icons.calendar_today_outlined, title: '10:30 AM', line: 'Visit confirmed', blue: true),
      ],
    ),
    _Page(
      title: 'Lab tests,\nfrom home',
      body: 'Book a test, pick a time and get the report in the app.',
      button: 'Continue',
      image: '$_art/in2.webp',
      cards: [
        _Chip(left: 16, top: 264, icon: Icons.home_outlined, title: 'Home collection', line: 'At your door'),
        _Chip(right: 14, top: 326, icon: Icons.description_outlined, title: 'Reports', line: 'Inside the app'),
      ],
    ),
    _Page(
      title: 'Care for your\nwhole family',
      body: 'Add parents and children, and keep their records together.',
      button: 'Get started',
      image: '$_art/in3.webp',
      cards: [
        _Chip(left: 16, top: 264, icon: Icons.group_outlined, title: 'Your family', line: 'One account'),
        _Chip(right: 14, top: 326, icon: Icons.description_outlined, title: 'Records', line: 'Kept together'),
      ],
    ),
  ];

  /// The built-in pages with whatever the portal changed laid over them.
  List<_Page> _content = _defaults;

  @override
  void initState() {
    super.initState();
    _content = _merge(ref.read(introOverridesProvider));
    ref.listenManual(introOverridesProvider, (_, next) {
      final merged = _merge(next);
      _precache(merged);
      if (mounted) setState(() => _content = merged);
    });
  }

  static List<_Page> _merge(List<IntroOverride> overrides) => [
        for (var i = 0; i < _defaults.length; i++)
          _defaults[i].withOverride(overrides.where((o) => o.page == i + 1).firstOrNull),
      ];

  void _precache(List<_Page> pages) {
    for (final p in pages) {
      final url = p.imageUrl;
      precacheImage(url != null ? CachedNetworkImageProvider(url) : AssetImage(p.image) as ImageProvider, context, onError: (_, _) {});
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _precache(_content);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    // Finishing the welcome rebuilds the router, so read the new one.
    final container = ProviderScope.containerOf(context, listen: false);
    await completeOnboarding(ref);
    final router = container.read(appRouterProvider);
    router.go(RoutePaths.home);
    final link = PendingLink.take();
    if (link != null) router.push(link);
  }

  Future<void> _logIn() async {
    // Finishing the welcome rebuilds the router, so read the new one.
    final container = ProviderScope.containerOf(context, listen: false);
    await completeOnboarding(ref);
    container.read(appRouterProvider).go(RoutePaths.login);
  }

  void _go(int page) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(page);
    } else {
      _pages.animateToPage(page, duration: AppMotion.page, curve: AppMotion.curve);
    }
  }

  /// Space under "Log in": it may sit beside a home indicator, but clears a button bar.
  static double _bottomRoom(double inset) => inset > 38 ? inset + 6 : (inset - 10 < 18 ? 18 : inset - 10);

  void _next() => _index >= _content.length - 1 ? _finish() : _go(_index + 1);

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: const Color(0xFF1C557F),
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: PopScope(
        canPop: _index == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _go(_index - 1);
        },
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2)),
          child: Scaffold(
            backgroundColor: const Color(0xFF247098),
            body: DecoratedBox(
              decoration: const BoxDecoration(image: DecorationImage(image: AssetImage('$_art/g_prem.webp'), fit: BoxFit.cover)),
              child: SafeArea(
                bottom: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(25, 8, 25, 0),
                      child: SizedBox(
                        height: 40,
                        child: Row(
                          children: [
                            if (_index > 0) ...[
                              _BackDot(onTap: () => _go(_index - 1)),
                              const SizedBox(width: 10),
                            ],
                            Image.asset('$_art/logo_w.png', width: 37, excludeFromSemantics: true),
                            const SizedBox(width: 9),
                            const Expanded(
                              child: Text('MediSlash',
                                  maxLines: 1,
                                  style: TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
                            ),
                            Material(
                              color: const Color(0x21FFFFFF),
                              shape: const StadiumBorder(),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: _finish,
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  child: Text('Skip', style: TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w600)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: PageView.builder(
                        controller: _pages,
                        itemCount: _content.length,
                        onPageChanged: (i) => setState(() => _index = i),
                        itemBuilder: (context, i) => _PageBody(page: _content[i], index: i, count: _content.length),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(25, 22, 25, 0),
                      child: FilledButton(
                        onPressed: _next,
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF0D1220),
                          minimumSize: const Size.fromHeight(54),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
                        ),
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
                          Flexible(child: Text(_content[_index].button, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700))),
                          const SizedBox(width: 10),
                          const Icon(Icons.arrow_forward_rounded, size: 19),
                        ]),
                      ),
                    ),
                    Semantics(
                      button: true,
                      label: 'Already with us? Log in',
                      excludeSemantics: true,
                      onTap: _logIn,
                      child: InkWell(
                        onTap: _logIn,
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(25, 13, 25, _bottomRoom(MediaQuery.paddingOf(context).bottom)),
                          child: const Text.rich(
                            TextSpan(text: 'Already with us? ', children: [
                              TextSpan(text: 'Log in', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                            ]),
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Color(0xB3FFFFFF), fontSize: 13.5),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final class _BackDot extends StatelessWidget {
  const _BackDot({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Back',
        excludeSemantics: true,
        onTap: onTap,
        child: Material(
          color: const Color(0x29FFFFFF),
          shape: const CircleBorder(),
          child: InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            child: const SizedBox(width: 35, height: 35, child: Icon(Icons.chevron_left_rounded, color: Colors.white, size: 24)),
          ),
        ),
      );
}

final class _PageBody extends StatelessWidget {
  const _PageBody({required this.page, required this.index, required this.count});

  final _Page page;
  final int index;
  final int count;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.contain,
              alignment: Alignment.bottomCenter,
              clipBehavior: Clip.none,
              child: _Visual(page),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(25, 34, 25, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  label: 'Page ${index + 1} of $count',
                  child: Row(children: [
                    for (var i = 0; i < count; i++)
                      Container(
                        width: i == index ? 42 : 23,
                        height: 4,
                        margin: const EdgeInsets.only(right: 6),
                        decoration: BoxDecoration(color: i == index ? const Color(0xFF6BDA80) : const Color(0x3DFFFFFF), borderRadius: BorderRadius.circular(4)),
                      ),
                  ]),
                ),
                const SizedBox(height: 18),
                Semantics(
                  header: true,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(page.title, style: const TextStyle(color: Colors.white, fontSize: 35.5, height: 1.1, fontWeight: FontWeight.w700, letterSpacing: -1.2)),
                  ),
                ),
                const SizedBox(height: 10),
                // Two lines of room on every page so the picture does not jump.
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 45),
                  child: Text(page.body, style: const TextStyle(color: Color(0xC2FFFFFF), fontSize: 15, height: 1.5)),
                ),
              ],
            ),
          ),
        ],
      );
}

/// The page picture: the one staff uploaded, with the built-in one underneath while it loads or if it fails.
Widget _picture(_Page page) {
  final built = Image.asset(page.image, fit: BoxFit.cover, excludeFromSemantics: true);
  final url = page.imageUrl;
  if (url == null) return built;
  return CachedNetworkImage(
    imageUrl: url,
    fit: BoxFit.cover,
    fadeInDuration: const Duration(milliseconds: 150),
    placeholder: (_, _) => built,
    errorWidget: (_, _, _) => built,
    imageBuilder: (_, provider) => Image(image: provider, fit: BoxFit.cover, excludeFromSemantics: true),
  );
}

/// Rings, the arch and its two floating cards on a 375-wide artboard.
final class _Visual extends StatelessWidget {
  const _Visual(this.page);

  final _Page page;

  static const _arch = BorderRadius.vertical(top: Radius.circular(141), bottom: Radius.circular(30));

  @override
  Widget build(BuildContext context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
        child: SizedBox(
          width: 375,
          height: 384,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              const Positioned(left: -43.5, top: -36, width: 462, height: 462, child: _Ring(border: Color(0x12FFFFFF))),
              const Positioned(left: 22.5, top: 30, width: 330, height: 330, child: _Ring(border: Color(0x21FFFFFF), glow: true)),
              Positioned(
                left: 46.5,
                top: 8,
                width: 282,
                height: 376,
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    borderRadius: _arch,
                    boxShadow: [BoxShadow(color: Color(0x99000000), blurRadius: 44, spreadRadius: -26, offset: Offset(0, 34))],
                    image: DecorationImage(image: AssetImage('$_art/s_card.webp'), fit: BoxFit.cover),
                  ),
                  child: ClipRRect(
                    borderRadius: _arch,
                    child: Stack(
                      children: [
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          height: page.cutOut ? 346 : 376,
                          child: _picture(page),
                        ),
                        const Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(borderRadius: _arch, border: Border.fromBorderSide(BorderSide(color: Color(0x47FFFFFF)))),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              for (final c in page.cards) Positioned(left: c.left, right: c.right, top: c.top, child: _ChipCard(c)),
            ],
          ),
        ),
      );
}

final class _Ring extends StatelessWidget {
  const _Ring({required this.border, this.glow = false});

  final Color border;
  final bool glow;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: border),
          gradient: glow ? const RadialGradient(radius: .5, colors: [Color(0x1FFFFFFF), Color(0x00FFFFFF)], stops: [0, .96]) : null,
        ),
      );
}

final class _ChipCard extends StatelessWidget {
  const _ChipCard(this.chip);

  final _Chip chip;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [BoxShadow(color: Color(0x8C000000), blurRadius: 28, spreadRadius: -16, offset: Offset(0, 18))],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: chip.blue ? const Color(0xFFE6F2FD) : const Color(0xFFE6F6EE), borderRadius: BorderRadius.circular(12)),
              child: Icon(chip.icon, size: 18, color: chip.blue ? const Color(0xFF0F7FCC) : const Color(0xFF0E7A4B)),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(chip.title, style: const TextStyle(color: Color(0xFF0D1220), fontSize: 13.5, height: 1.25, fontWeight: FontWeight.w700)),
                Text(chip.line, style: const TextStyle(color: Color(0xFF667085), fontSize: 11, height: 1.4)),
              ],
            ),
          ],
        ),
      );
}

final class _Page {
  const _Page({required this.title, required this.body, required this.button, required this.image, required this.cards, this.cutOut = false, this.imageUrl});

  /// This page with the portal's changes laid over it; empty fields keep the built-in value.
  _Page withOverride(IntroOverride? o) {
    if (o == null) return this;
    return _Page(
      title: o.title ?? title,
      body: o.body ?? body,
      button: o.button ?? button,
      image: image,
      imageUrl: o.imageUrl,
      cutOut: o.cutOut ?? (o.imageUrl != null ? false : cutOut),
      cards: [
        cards[0].withText(o.chip1Title, o.chip1Line),
        cards[1].withText(o.chip2Title, o.chip2Line),
      ],
    );
  }

  /// Address of a picture uploaded in the portal; null shows the built-in [image].
  final String? imageUrl;

  final String title;
  final String body;
  final String button;
  final String image;
  final List<_Chip> cards;

  /// A cut-out person standing on the arch, rather than a full photo.
  final bool cutOut;
}

final class _Chip {
  const _Chip({this.left, this.right, required this.top, required this.icon, required this.title, required this.line, this.blue = false});

  _Chip withText(String? newTitle, String? newLine) =>
      _Chip(left: left, right: right, top: top, icon: icon, title: newTitle ?? title, line: newLine ?? line, blue: blue);

  final double? left;
  final double? right;
  final double top;
  final IconData icon;
  final String title;
  final String line;
  final bool blue;
}
