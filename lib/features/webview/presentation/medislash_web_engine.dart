import "dart:collection";

import "package:flutter/foundation.dart";
import "package:flutter/material.dart";
import "package:flutter_inappwebview/flutter_inappwebview.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:permission_handler/permission_handler.dart";
import "package:url_launcher/url_launcher.dart";

import "package:medislashapk/core/utils/domain_policy.dart";
import "package:medislashapk/core/utils/web_download_helper.dart";
import "package:medislashapk/features/webview/presentation/webview_providers.dart";
import "package:medislashapk/shared/widgets/fallback_error_view.dart";
import "package:medislashapk/shared/widgets/shimmer_web_loader.dart";

/// Web content surface for medislash.in — tuned for responsiveness, uploads,
/// media permissions, and downloads while staying domain-safe.
final class MedislashWebEngine extends ConsumerStatefulWidget {
  const MedislashWebEngine({super.key});

  @override
  ConsumerState<MedislashWebEngine> createState() => _MedislashWebEngineState();
}

final class _MedislashWebEngineState extends ConsumerState<MedislashWebEngine> {
  PullToRefreshController? _pullCtrl;
  bool _firstPageReady = false;

  /// Mobile viewport tightening + pinch-zoom smoothing.
  static final UnmodifiableListView<UserScript> _bootstrapScripts =
      UnmodifiableListView<UserScript>([
        UserScript(
          source: '''
(function(){
  try {
    var meta = document.querySelector('meta[name="viewport"]');
    if (!meta) {
      meta = document.createElement('meta');
      meta.setAttribute('name','viewport');
      document.head.appendChild(meta);
    }
    meta.setAttribute(
      'content',
      'width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no, viewport-fit=cover'
    );
  } catch (e) {}
})();
''',
          injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
        ),
      ]);

  static const String _mobileUserAgent =
      "Mozilla/5.0 (Linux; Android 13; Pixel 8) AppleWebKit/537.36 "
      "(KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36 MedislashApp/1.0";

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _pullCtrl ??= PullToRefreshController(
      settings: PullToRefreshSettings(
        color: Theme.of(context).colorScheme.primary,
        backgroundColor: Theme.of(context).colorScheme.surface,
      ),
      onRefresh: () async {
        final c = ref.read(webControllerProvider);
        await c?.reload();
      },
    );
  }

  @override
  void dispose() {
    _pullCtrl = null;
    super.dispose();
  }

  Future<PermissionResponse?> _grantMedia(
    InAppWebViewController controller,
    PermissionRequest request,
  ) async {
    for (final resource in request.resources) {
      if (resource == PermissionResourceType.CAMERA ||
          resource == PermissionResourceType.CAMERA_AND_MICROPHONE) {
        await Permission.camera.request();
      }
      if (resource == PermissionResourceType.MICROPHONE ||
          resource == PermissionResourceType.CAMERA_AND_MICROPHONE) {
        await Permission.microphone.request();
      }
    }
    return PermissionResponse(
      action: PermissionResponseAction.GRANT,
      resources: request.resources,
    );
  }

  Future<GeolocationPermissionShowPromptResponse?>
  _onGeolocationPermissionsShowPrompt(
    InAppWebViewController controller,
    String origin,
  ) async {
    var status = await Permission.locationWhenInUse.status;
    if (!status.isGranted && !status.isLimited) {
      status = await Permission.locationWhenInUse.request();
    }

    final allow = status.isGranted || status.isLimited;
    if (kDebugMode) {
      debugPrint(
        "Web geolocation prompt for $origin -> permission status: $status",
      );
    }

    if (!allow && mounted) {
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger?.hideCurrentSnackBar();
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            status.isPermanentlyDenied
                ? "Location permission is permanently denied. Enable it from app settings."
                : "Location permission denied. Please allow location to continue.",
          ),
          action: status.isPermanentlyDenied
              ? SnackBarAction(
                  label: "Settings",
                  onPressed: () {
                    openAppSettings();
                  },
                )
              : null,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }

    return GeolocationPermissionShowPromptResponse(
      allow: allow,
      origin: origin,
      retain: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = ref.watch(webLoadProgressProvider);
    ref.listen<String>(
      navigationUrlProvider,
      (previous, next) async {
        if (previous != next && mounted) {
          final ctrl = ref.read(webControllerProvider);
          if (ctrl != null) {
            await ctrl.loadUrl(
              urlRequest: URLRequest(url: WebUri(next)),
            );
          }
          ref.read(webLastErrorProvider.notifier).state = null;
        }
      },
    );

    final targetUrl = ref.watch(navigationUrlProvider);
    final err = ref.watch(webLastErrorProvider);

    final showSkeleton = err == null &&
        (!_firstPageReady || (progress > 0 && progress < 100));

    final stackChild = AbsorbPointer(
      absorbing: err != null,
      child: InAppWebView(
        initialSettings: InAppWebViewSettings(
          javaScriptEnabled: true,
          javaScriptCanOpenWindowsAutomatically: false,
          domStorageEnabled: true,
          databaseEnabled: true,
          cacheEnabled: true,
          clearCache: false,
          mixedContentMode: MixedContentMode.MIXED_CONTENT_COMPATIBILITY_MODE,
          thirdPartyCookiesEnabled: true,
          useShouldOverrideUrlLoading: true,
          useHybridComposition: true,
          loadsImagesAutomatically: true,
          transparentBackground: false,
          horizontalScrollBarEnabled: false,
          verticalScrollBarEnabled: false,
          supportZoom: false,
          builtInZoomControls: false,
          displayZoomControls: false,
          useWideViewPort: true,
          disableContextMenu: true,
          mediaPlaybackRequiresUserGesture: false,
          allowsInlineMediaPlayback: true,
          disableVerticalScroll: false,
          disableHorizontalScroll: false,
          isInspectable: false,
          geolocationEnabled: true,
          useOnDownloadStart: true,
          userAgent: _mobileUserAgent,
        ),
        initialUserScripts: _bootstrapScripts,
        initialUrlRequest: URLRequest(url: WebUri(targetUrl)),
        pullToRefreshController: _pullCtrl,
        onWebViewCreated: (c) async {
          ref.read(webControllerProvider.notifier).state = c;
        },
        onProgressChanged: (c, prog) async {
          ref.read(webCanGoBackProvider.notifier).state =
              await c.canGoBack();
          ref.read(webLoadProgressProvider.notifier).state = prog;
          if (prog >= 100) {
            ref.read(webLastErrorProvider.notifier).state = null;
          }
        },
        onLoadStart: (InAppWebViewController c, WebUri? url) {
          if (mounted) {
            setState(() => _firstPageReady = false);
          }
          ref.read(webLastErrorProvider.notifier).state = null;
          ref.read(webLoadProgressProvider.notifier).state = 5;
        },
        shouldOverrideUrlLoading: (controller, action) async {
          final uri = action.request.url;
          if (uri == null) {
            return NavigationActionPolicy.ALLOW;
          }
          final parsed = Uri.parse(uri.toString());
          if (shouldOpenExternally(parsed)) {
            if (await canLaunchUrl(parsed)) {
              await launchUrl(
                parsed,
                mode: LaunchMode.externalApplication,
              );
            }
            return NavigationActionPolicy.CANCEL;
          }
          if (!isMedislashHost(parsed)) {
            final ok = await canLaunchUrl(parsed);
            if (ok) {
              await launchUrl(parsed, mode: LaunchMode.externalApplication);
            }
            return NavigationActionPolicy.CANCEL;
          }
          return NavigationActionPolicy.ALLOW;
        },
        onPermissionRequest: _grantMedia,
        onGeolocationPermissionsShowPrompt:
            _onGeolocationPermissionsShowPrompt,
        onReceivedError: (controller, req, webErr) async {
          if (!(req.isForMainFrame ?? true)) return;
          if (mounted) {
            setState(() => _firstPageReady = false);
          }
          ref.read(webLoadProgressProvider.notifier).state = 0;
          await _pullCtrl?.endRefreshing();
          ref.read(webLastErrorProvider.notifier).state = webErr.description;
        },
        onLoadStop: (controller, _) async {
          await _pullCtrl?.endRefreshing();
          ref.read(webCanGoBackProvider.notifier).state =
              await controller.canGoBack();
          ref.read(webLoadProgressProvider.notifier).state = 100;
          if (mounted) {
            setState(() => _firstPageReady = true);
          }
        },
        onDownloadStartRequest: (controller, r) async {
          final messenger = ScaffoldMessenger.maybeOf(context);
          messenger?.hideCurrentSnackBar();
          messenger?.showSnackBar(
            SnackBar(
              content: Text("Downloading ${r.suggestedFilename ?? "file"}…"),
              behavior: SnackBarBehavior.floating,
            ),
          );
          await WebDownloadHelper.instance.saveFromRequest(r);
          if (!mounted) return;
          messenger?.hideCurrentSnackBar();
          messenger?.showSnackBar(
            const SnackBar(
              content: Text(
                "Download saved under app Documents. Files can be exported from device storage.",
              ),
              behavior: SnackBarBehavior.floating,
            ),
          );
        },
      ),
    );

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
      child: ColoredBox(
        color: theme.colorScheme.surface,
        child: Stack(
        fit: StackFit.expand,
        children: [
          stackChild,
          if (progress > 0 && progress < 100)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(
                minHeight: 2,
                value: progress / 100,
                backgroundColor:
                    theme.colorScheme.surfaceContainerHighest.withValues(alpha: .4),
              ),
            ),
          if (showSkeleton)
            ColoredBox(
              color: theme.colorScheme.surface,
              child: const ShimmerWebLoader(),
            ),
          if (err != null)
            FallbackErrorView(
              message: err,
              onRetry: () async {
                ref.read(webLastErrorProvider.notifier).state = null;
                final ctrl = ref.read(webControllerProvider);
                await ctrl?.reload();
              },
            ),
        ],
        ),
      ),
    );
  }
}
