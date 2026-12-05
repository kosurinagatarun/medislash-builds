import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:medislashapk/core/constants/app_strings.dart';
import 'package:medislashapk/core/theme/app_theme.dart';

/// App opening of design v1.0, played once above the app while it loads underneath.
final class OpeningOverlay extends StatefulWidget {
  const OpeningOverlay({super.key, required this.child});

  final Widget child;

  @override
  State<OpeningOverlay> createState() => _OpeningOverlayState();
}

final class _OpeningOverlayState extends State<OpeningOverlay> {
  bool _leaving = false;
  bool _gone = false;

  @override
  Widget build(BuildContext context) => Stack(
        textDirection: TextDirection.ltr,
        fit: StackFit.expand,
        children: [
          ExcludeSemantics(excluding: !_leaving, child: widget.child),
          if (!_gone)
            IgnorePointer(
              ignoring: _leaving,
              child: AnimatedOpacity(
                opacity: _leaving ? 0 : 1,
                duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 260),
                onEnd: () {
                  if (_leaving) setState(() => _gone = true);
                },
                child: OpeningView(
                  onDone: () => setState(() {
                    _leaving = true;
                    if (MediaQuery.disableAnimationsOf(context)) _gone = true;
                  }),
                ),
              ),
            ),
        ],
      );
}

const _markAsset = 'assets/design/mark_full.png';

/// Seconds on the opening timeline.
const _total = 2.75;

/// The heart mark focuses in, one band of light passes and the name is typeset.
final class OpeningView extends StatefulWidget {
  const OpeningView({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<OpeningView> createState() => _OpeningViewState();
}

final class _OpeningViewState extends State<OpeningView> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (_total * 1000).round()),
    animationBehavior: AnimationBehavior.preserve,
  );
  Timer? _still;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    unawaited(_start());
  }

  Future<void> _start() async {
    final still = MediaQuery.disableAnimationsOf(context);
    // Decode the mark first so the focus-in never starts on an empty frame.
    await precacheImage(const AssetImage(_markAsset), context, onError: (_, _) {});
    if (!mounted) return;
    if (still) {
      _c.value = 1;
      _still = Timer(const Duration(milliseconds: 800), widget.onDone);
    } else {
      await _c.forward();
      if (mounted) widget.onDone();
    }
  }

  @override
  void dispose() {
    _still?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(statusBarColor: Colors.transparent),
      child: Semantics(
        label: '${AppStrings.appTitle}. Your key to better health',
        excludeSemantics: true,
        child: Material(
          type: MaterialType.transparency,
          child: LayoutBuilder(
            builder: (context, box) => AnimatedBuilder(
              animation: _c,
              builder: (context, _) => _frame(box.biggest, _c.value * _total, dark),
            ),
          ),
        ),
      ),
    );
  }

  double _at(double t, double delay, double length, Curve curve) => curve.transform(((t - delay) / length).clamp(0.0, 1.0));

  Widget _frame(Size size, double t, bool dark) {
    // Drawn on a 375 x 812 artboard, scaled to the phone.
    final s = math.min(size.width / 375, size.height / 700);
    final shift = (size.height - 812 * s) * 0.4;
    double y(double v) => v * s + shift;

    final aura = _at(t, 0, 2.4, const Cubic(.2, .7, .2, 1));
    final focus = _at(t, .1, 1.05, const Cubic(.16, .84, .2, 1));
    final gleam = _at(t, 1.05, 1.05, const Cubic(.45, .05, .3, 1));
    final tag = _at(t, 1.25, .8, Curves.easeOut);
    final hair = _at(t, 1.35, .9, const Cubic(.3, .7, .2, 1));

    return CustomPaint(
      painter: _OpeningBackground(dark),
      child: Stack(
        children: [
          Positioned(
            left: size.width / 2 - 190 * s,
            top: y(158),
            width: 380 * s,
            height: 380 * s,
            child: Opacity(
              opacity: aura,
              child: Transform.scale(
                scale: .55 + .45 * aura,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: dark
                          ? const [Color(0x4D46B4EB), Color(0x243CC896), Color(0x003CC896)]
                          : const [Color(0x332EA0D7), Color(0x1F3BBE8C), Color(0x003BBE8C)],
                      stops: const [0, .48, 1],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: size.width / 2 - 75 * s,
            top: y(424),
            width: 150 * s,
            height: 16 * s,
            child: Opacity(
              opacity: focus,
              child: Transform.scale(
                scaleX: .4 + .6 * focus,
                child: CustomPaint(painter: _Floor(dark ? const Color(0x80000000) : const Color(0x2914466E))),
              ),
            ),
          ),
          Positioned(
            left: size.width / 2 - 88 * s,
            top: y(262),
            width: 176 * s,
            height: 149 * s,
            child: _mark(s, focus, gleam),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: y(460),
            child: ClipRect(
              child: Padding(
                padding: EdgeInsets.only(bottom: 3 * s),
                child: Row(
                  textDirection: TextDirection.ltr,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final (n, letter) in 'MediSlash'.split('').indexed) _letter(letter, _at(t, .62 + n * .042, .7, const Cubic(.16, .9, .2, 1)), s, dark),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: y(517),
            child: Opacity(
              opacity: tag,
              child: Text(
                'Your key to better health',
                textAlign: TextAlign.center,
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontFamily: 'Figtree',
                  fontSize: 13.5 * s,
                  height: 1.45,
                  fontWeight: FontWeight.w500,
                  letterSpacing: (2.6 + (.35 - 2.6) * tag) * s,
                  color: dark ? const Color(0xFFA9C4E2) : const Color(0xFF5A6C88),
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ),
          Positioned(
            left: size.width / 2 - 17 * s,
            bottom: 62 * s,
            width: 34 * s,
            height: 2 * s,
            child: Opacity(
              opacity: hair,
              child: Transform.scale(
                scaleX: hair,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.all(Radius.circular(2)),
                    gradient: LinearGradient(colors: [Color(0xFF1E75BD), Color(0xFF2BB583)]),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _mark(double s, double focus, double gleam) {
    Widget image = Image.asset(_markAsset, fit: BoxFit.contain, excludeFromSemantics: true, filterQuality: FilterQuality.medium);
    if (gleam > 0 && gleam < 1) {
      image = ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (r) {
          final centre = Offset(r.width * (-.9 + 2.8 * gleam), r.height / 2);
          const direction = Offset(.927, .375);
          final half = r.width * .37;
          return ui.Gradient.linear(
            centre - direction * half,
            centre + direction * half,
            const [Color(0x00FFFFFF), Color(0xE0FFFFFF), Color(0x00FFFFFF)],
            const [0, .5, 1],
          );
        },
        child: image,
      );
    }
    Widget mark = Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        Transform.translate(
          offset: Offset(0, 22 * s),
          child: ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: 11 * s, sigmaY: 11 * s, tileMode: TileMode.decal),
            child: Image.asset(_markAsset, fit: BoxFit.contain, color: const Color(0x2B106E78), colorBlendMode: BlendMode.srcIn, excludeFromSemantics: true),
          ),
        ),
        image,
      ],
    );
    final blur = 16 * (1 - focus) * s;
    if (blur > .05) {
      mark = ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur, tileMode: TileMode.decal), child: mark);
    }
    return Opacity(opacity: focus, child: Transform.scale(scale: 1.22 - .22 * focus, child: mark));
  }

  Widget _letter(String letter, double v, double s, bool dark) => Opacity(
        opacity: v.clamp(0.0, 1.0),
        child: FractionalTranslation(
          translation: Offset(0, 1.05 * (1 - v)),
          child: Text(
            letter,
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              fontFamily: 'Figtree',
              fontSize: 40 * s,
              height: 1.15,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.4 * s,
              color: dark ? Colors.white : const Color(0xFF0C2D55),
              decoration: TextDecoration.none,
            ),
          ),
        ),
      );
}

/// Soft white to pale blue ellipse (deep navy in dark).
final class _OpeningBackground extends CustomPainter {
  const _OpeningBackground(this.dark);

  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = dark
        ? const [Color(0xFF15416B), Color(0xFF0D2B4C), Color(0xFF081C34), Color(0xFF051223)]
        : const [Color(0xFFFFFFFF), Color(0xFFFBFDFF), Color(0xFFEEF6FD), Color(0xFFE2EFFA)];
    final centre = Offset(size.width * .5, size.height * .36);
    final rx = size.width * 1.25;
    final matrix = Matrix4.identity()
      ..translateByDouble(centre.dx, centre.dy, 0, 1)
      ..scaleByDouble(1, size.height * .72 / rx, 1, 1)
      ..translateByDouble(-centre.dx, -centre.dy, 0, 1);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..shader = ui.Gradient.radial(centre, rx, colors, const [0, .38, .70, 1], TileMode.clamp, matrix.storage),
    );
  }

  @override
  bool shouldRepaint(_OpeningBackground old) => old.dark != dark;
}

/// Soft elliptical shadow under the mark.
final class _Floor extends CustomPainter {
  const _Floor(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale(1, size.height / size.width)
      ..drawCircle(
        Offset.zero,
        size.width / 2,
        Paint()..shader = ui.Gradient.radial(Offset.zero, size.width / 2, [color, color.withValues(alpha: 0)]),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_Floor old) => old.color != color;
}
