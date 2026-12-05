import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/config/app_config.dart';
import 'package:medislashapk/core/config/app_update.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/shared/widgets/page_parts.dart';

/// Website `Webpage.jsx` — `GET get_web_page/page/{id}` → render `data.body`.
final cmsPageProvider = FutureProvider.family<Map<String, dynamic>, int>((ref, pageId) async {
  final res = await ref.read(apiClientProvider).get('${ApiEndpoints.getWebPage}/$pageId');
  return res.mapData ?? {};
});

String cmsPageHtml(Map<String, dynamic> data) {
  for (final key in ['body', 'description', 'content']) {
    final value = data[key]?.toString().trim() ?? '';
    if (value.isNotEmpty) return value;
  }
  return '';
}

final _blankBlock = RegExp(r'<(p|h[1-6])[^>]*>(\s|&nbsp;|<br\s*/?>|<span[^>]*>|</span>|\uFEFF)*</\1>', caseSensitive: false);
final _inlineStyle = RegExp(r'''\s(style|color|bgcolor)\s*=\s*("[^"]*"|'[^']*')''', caseSensitive: false);
final _leadingHeading = RegExp(r'^\s*<h[1-3][^>]*>(.*?)</h[1-3]>', caseSensitive: false, dotAll: true);

/// Page text as the CMS wrote it, minus empty spacer blocks, fixed inline
/// colours (they break the dark theme) and a first heading that only repeats
/// one of the [titles].
String cmsReadableHtml(String html, List<String> titles) {
  var out = html.replaceAll(_inlineStyle, '').replaceAll(_blankBlock, '');
  final first = _leadingHeading.firstMatch(out);
  if (first != null) {
    String plain(String v) => v.replaceAll(RegExp(r'<[^>]*>'), '').replaceAll('&amp;', '&').trim().toLowerCase();
    if (titles.map(plain).contains(plain(first.group(1)!))) out = out.substring(first.end);
  }
  return out.trim();
}

Map<String, Style> _cmsStyles() {
  final heading = Style(
    color: AppColors.textMuted,
    fontSize: FontSize(13),
    fontWeight: FontWeight.w600,
    lineHeight: const LineHeight(1.4),
    margin: Margins.only(top: 18, bottom: 6),
  );
  return {
    'body': Style(margin: Margins.zero, padding: HtmlPaddings.zero, color: AppColors.textPrimary, fontFamily: 'Figtree', fontSize: FontSize(13.5), lineHeight: const LineHeight(1.55)),
    'p': Style(margin: Margins.only(top: 0, bottom: 10)),
    'h1': heading,
    'h2': heading,
    'h3': heading,
    'h4': heading,
    'ul': Style(margin: Margins.only(top: 0, bottom: 10), padding: HtmlPaddings.only(left: 18)),
    'ol': Style(margin: Margins.only(top: 0, bottom: 10), padding: HtmlPaddings.only(left: 18)),
    'li': Style(margin: Margins.only(bottom: 4)),
    'blockquote': Style(margin: Margins.only(bottom: 10), padding: HtmlPaddings.only(left: 12), border: Border(left: BorderSide(color: AppColors.primary, width: 2))),
    'a': Style(color: AppColors.primary, textDecoration: TextDecoration.none),
  };
}

/// Text of one CMS page (About us, Privacy policy, Terms, Payment policy, Legal).
final class CmsWebViewScreen extends ConsumerWidget {
  const CmsWebViewScreen({super.key, required this.pageId, required this.title});

  final int pageId;
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(cmsPageProvider(pageId));
    final heading = Semantics(
      header: true,
      child: Text(title, style: TextStyle(color: AppColors.textPrimary, fontSize: 25, height: 1.25, fontWeight: FontWeight.w700, letterSpacing: -0.6)),
    );
    const padding = EdgeInsets.fromLTRB(AppSpacing.screen, 10, AppSpacing.screen, 28);
    return PageShell(
      title: title,
      body: page.when(
        loading: () => Semantics(
          label: 'Loading',
          child: ListView(
            padding: padding,
            children: [
              heading,
              for (var i = 0; i < 3; i++)
                const SkeletonSweep(
                  child: Padding(
                    padding: EdgeInsets.only(top: 34),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SkeletonLine(height: 10),
                        SizedBox(height: 14),
                        SkeletonLine(height: 10),
                        SizedBox(height: 14),
                        SkeletonLine(width: 0.58, height: 10),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        error: (e, _) => ErrorStateView(message: e.toString(), onRetry: () => ref.invalidate(cmsPageProvider(pageId))),
        data: (data) {
          final html = cmsReadableHtml(cmsPageHtml(data), [title, data['title']?.toString() ?? '']);
          if (html.isEmpty) {
            return const EmptyStateView(
              title: 'Content unavailable',
              subtitle: 'This page has no content yet. Please try again later.',
              icon: Icons.article_outlined,
            );
          }
          return ListView(
            padding: padding,
            children: [
              heading,
              const SizedBox(height: 12),
              Html(
                data: html,
                style: _cmsStyles(),
                onLinkTap: (url, _, _) {
                  final uri = Uri.tryParse(url ?? '');
                  if (uri != null) launchUrl(uri, mode: LaunchMode.externalApplication);
                },
              ),
              const DsFootnote('The page text loads from your website.'),
            ],
          );
        },
      ),
    );
  }
}

/// Index of the legal pages; the website's own legal notice stays one tap away.
final class LegalScreen extends ConsumerWidget {
  const LegalScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notice = ref.watch(cmsPageProvider(5)).valueOrNull;
    return PageShell(
      title: 'Legal',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 8, AppSpacing.screen, 28),
        children: [
          DsGroup(
            children: [
              DsRow(title: 'Privacy policy', icon: Icons.lock_outline_rounded, onTap: () => context.push(RoutePaths.privacyPolicy)),
              DsRow(title: 'Terms and conditions', icon: Icons.description_outlined, tone: DsTone.green, onTap: () => context.push(RoutePaths.terms)),
              DsRow(title: 'Payment policy', icon: Icons.credit_card_rounded, onTap: () => context.push(RoutePaths.paymentPolicy)),
              if (notice != null && cmsPageHtml(notice).isNotEmpty)
                DsRow(title: 'Legal notice', icon: Icons.gavel_rounded, tone: DsTone.green, onTap: () => context.push(RoutePaths.legalNotice)),
            ],
          ),
        ],
      ),
    );
  }
}

const _maintenanceText = 'We are doing some maintenance. Please try again soon.';

final class MaintenanceScreen extends ConsumerWidget {
  const MaintenanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider).valueOrNull;
    final message = configValue(config, 'web_technical_issue_message', _maintenanceText);
    return PageShell(
      showBack: false,
      body: StateBody(raised: true, title: 'Back shortly', message: message.trim().isEmpty ? _maintenanceText : message, icon: Icons.build_outlined),
    );
  }
}

final class AppErrorScreen extends StatelessWidget {
  const AppErrorScreen({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) => PageShell(
        title: 'Something broke',
        bottom: DsButton('Try again', onPressed: () => context.canPop() ? context.pop() : context.go(RoutePaths.home)),
        body: StateBody(title: 'That did not work', message: message ?? 'Check your connection and try again.', icon: Icons.warning_amber_rounded),
      );
}

/// Blocking force-update (cannot dismiss). Soft optional prompts are not used while debugging.
final class ForceUpdateScreen extends ConsumerWidget {
  const ForceUpdateScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(appUpdateStatusProvider);
    final status = async.valueOrNull;
    return PopScope(
      canPop: false,
      child: PageShell(
        showBack: false,
        routed: false,
        bottom: status == null ? null : DsButton('Update now', kind: DsButtonKind.success, onPressed: () => openAppStore(status.policy)),
        body: async.when(
          loading: () => const LoadingView(message: 'Checking for updates'),
          error: (e, _) => ErrorStateView(message: e.toString(), onRetry: () => ref.invalidate(appUpdateStatusProvider)),
          data: (status) {
            final p = status.policy;
            return StateBody(
              raised: true,
              title: p.title,
              message: p.message,
              icon: Icons.file_download_outlined,
              child: p.latestVersion.isEmpty
                  ? null
                  : Text('Latest: ${p.latestVersion}${p.latestBuild != null ? ' (${p.latestBuild})' : ''}', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
            );
          },
        ),
      ),
    );
  }
}

final class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key});

  @override
  Widget build(BuildContext context) => PageShell(
        title: 'Not found',
        bottom: DsButton('Go home', onPressed: () => context.go(RoutePaths.home)),
        body: const StateBody(title: 'Page not found', message: 'The page may have moved.', art: 'art_eye'),
      );
}

final class ExternalWebViewScreen extends StatelessWidget {
  const ExternalWebViewScreen({super.key, required this.url, required this.title});

  final String url;
  final String title;

  @override
  Widget build(BuildContext context) {
    return MedislashScaffold(
      title: title,
      body: InAppWebView(initialUrlRequest: URLRequest(url: WebUri(url))),
    );
  }
}
