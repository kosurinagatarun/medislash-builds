import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/shared/utils/svg_sanitize.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';

bool isNetworkSvgUrl(String? url) {
  final path = (url ?? '').split('?').first.toLowerCase();
  return path.endsWith('.svg');
}

final _svgCache = <String, String>{};
final _svgInflight = <String, Future<String>>{};
final _svgDio = Dio(
  BaseOptions(
    connectTimeout: const Duration(seconds: 8),
    receiveTimeout: const Duration(seconds: 10),
    responseType: ResponseType.plain,
  ),
);

Future<String> loadSanitizedSvg(String url) {
  final cached = _svgCache[url];
  if (cached != null) return Future.value(cached);
  return _svgInflight.putIfAbsent(url, () async {
    try {
      final res = await _svgDio.get<String>(url);
      final raw = res.data?.toString() ?? '';
      final sanitized = sanitizeSvgForFlutter(raw);
      _svgCache[url] = sanitized;
      return sanitized;
    } finally {
      _svgInflight.remove(url);
    }
  });
}

/// Decode cache width from logical size × device pixel ratio (capped).
int? mediaMemCachePx(BuildContext context, double? logicalPx, {int max = 1200}) {
  if (logicalPx == null || !logicalPx.isFinite || logicalPx <= 0) return null;
  final dpr = MediaQuery.devicePixelRatioOf(context);
  return (logicalPx * dpr).round().clamp(48, max);
}

/// Renders API media that may be raster (jpg/png/webp) or SVG.
/// Always downsamples to on-screen size so large CDN photos open fast.
final class NetworkMediaImage extends StatelessWidget {
  const NetworkMediaImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.color,
    this.borderRadius,
    this.placeholderIcon = Icons.medical_services_outlined,
    this.backgroundColor,
    this.memCacheWidth,
    this.memCacheHeight,
  });

  final String? url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Alignment alignment;
  final Color? color;
  final BorderRadius? borderRadius;
  final IconData placeholderIcon;
  final Color? backgroundColor;
  final int? memCacheWidth;
  final int? memCacheHeight;

  @override
  Widget build(BuildContext context) {
    final resolved = resolveMediaUrl(url);
    final bg = backgroundColor ?? AppColors.primaryBlue.withValues(alpha: 0.08);

    Widget child;
    if (resolved.isEmpty) {
      child = _placeholder(bg);
    } else if (isNetworkSvgUrl(resolved)) {
      child = _SanitizedNetworkSvg(
        url: resolved,
        width: width,
        height: height,
        fit: fit,
        color: color,
        backgroundColor: bg,
        placeholderIcon: placeholderIcon,
      );
    } else {
      child = LayoutBuilder(
        builder: (context, constraints) {
          final logicalW = width ??
              (constraints.maxWidth.isFinite && constraints.maxWidth < double.infinity
                  ? constraints.maxWidth
                  : null);
          final logicalH = height ??
              (constraints.maxHeight.isFinite && constraints.maxHeight < double.infinity
                  ? constraints.maxHeight
                  : null);
          final cacheW = memCacheWidth ?? mediaMemCachePx(context, logicalW);
          final cacheH = memCacheHeight ?? mediaMemCachePx(context, logicalH, max: 1400);

          return CachedNetworkImage(
            imageUrl: resolved,
            width: width,
            height: height,
            fit: fit,
            alignment: alignment,
            color: color,
            memCacheWidth: cacheW,
            memCacheHeight: cacheW == null ? cacheH : null,
            filterQuality: FilterQuality.medium,
            fadeInDuration: const Duration(milliseconds: 80),
            fadeOutDuration: Duration.zero,
            errorListener: (_) {},
            // Still placeholder: dozens of animated shimmers drop frames on scroll.
            placeholder: (_, __) => ColoredBox(color: bg),
            errorWidget: (_, __, ___) => _placeholder(bg),
          );
        },
      );
    }

    final sized = SizedBox(width: width, height: height, child: child);
    if (borderRadius == null) return sized;
    return ClipRRect(borderRadius: borderRadius!, child: sized);
  }

  Widget _placeholder(Color bg) {
    return ColoredBox(
      color: bg,
      child: Center(
        child: Icon(
          placeholderIcon,
          color: color ?? AppColors.primaryBlue,
          size: ((width ?? height ?? 40) * 0.45).clamp(16, 28),
        ),
      ),
    );
  }
}

final class _SanitizedNetworkSvg extends StatelessWidget {
  const _SanitizedNetworkSvg({
    required this.url,
    required this.width,
    required this.height,
    required this.fit,
    required this.color,
    required this.backgroundColor,
    required this.placeholderIcon,
  });

  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Color? color;
  final Color backgroundColor;
  final IconData placeholderIcon;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: loadSanitizedSvg(url),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return ColoredBox(color: backgroundColor);
        }
        final data = snap.data?.trim() ?? '';
        if (snap.hasError || data.isEmpty) {
          return ColoredBox(
            color: backgroundColor,
            child: Center(
              child: Icon(
                placeholderIcon,
                color: color ?? AppColors.primaryBlue,
                size: ((width ?? height ?? 40) * 0.45).clamp(16, 28),
              ),
            ),
          );
        }
        try {
          return SvgPicture.string(
            data,
            width: width,
            height: height,
            fit: fit,
            colorFilter: color == null ? null : ColorFilter.mode(color!, BlendMode.srcIn),
            placeholderBuilder: (_) => ColoredBox(color: backgroundColor),
          );
        } catch (_) {
          return ColoredBox(
            color: backgroundColor,
            child: Center(
              child: Icon(
                placeholderIcon,
                color: color ?? AppColors.primaryBlue,
                size: ((width ?? height ?? 40) * 0.45).clamp(16, 28),
              ),
            ),
          );
        }
      },
    );
  }
}
