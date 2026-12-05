import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:medislashapk/core/routing/deep_link_mapper.dart';
import 'package:medislashapk/core/routing/deep_link_router_bridge.dart';

/// Listens for cold and warm app links and hands the in-app path to [onPath].
///
/// This sits above the router, so it is given a callback rather than looking the router up.
final class DeepLinkListener extends StatefulWidget {
  const DeepLinkListener({super.key, required this.onPath, required this.child});

  final ValueChanged<String> onPath;
  final Widget child;

  @override
  State<DeepLinkListener> createState() => _DeepLinkListenerState();
}

final class _DeepLinkListenerState extends State<DeepLinkListener> {
  StreamSubscription<Uri>? _linkSub;
  String? _last;
  DateTime _lastAt = DateTime(2000);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      DeepLinkRouterBridge.onNavigate = _navigate;
      try {
        final links = AppLinks();
        _linkSub = links.uriLinkStream.listen(_handleUri, onError: (_) {});
        final initial = await links.getInitialLink();
        if (initial != null) _handleUri(initial);
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    if (DeepLinkRouterBridge.onNavigate == _navigate) DeepLinkRouterBridge.onNavigate = null;
    unawaited(_linkSub?.cancel());
    super.dispose();
  }

  void _handleUri(Uri uri) {
    // The first link can arrive both as the initial link and on the stream.
    final now = DateTime.now();
    if (uri.toString() == _last && now.difference(_lastAt) < const Duration(seconds: 2)) return;
    _last = uri.toString();
    _lastAt = now;
    final path = DeepLinkMapper.mapUri(uri);
    if (path != null) {
      _navigate(path);
    } else if (DeepLinkMapper.isWebsite(uri)) {
      // A website page with no app screen (an article, say): show it in an in-app browser tab,
      // which does not bounce back into the app.
      unawaited(launchUrl(uri, mode: LaunchMode.inAppBrowserView));
    }
  }

  void _navigate(String path) {
    if (mounted) widget.onPath(path);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
