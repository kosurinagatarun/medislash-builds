import "package:flutter/foundation.dart";
import "package:flutter_inappwebview/flutter_inappwebview.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "package:medislashapk/core/constants/app_urls.dart";

/// Shared WebView runtime state observable from the shell/AppBar/back handler.
final webControllerProvider =
    StateProvider<InAppWebViewController?>((ref) => null);

/// 0 hides the progress bar; 1..100 shows Material linear progress.
final webLoadProgressProvider = StateProvider<int>((ref) => 0);

final webCanGoBackProvider = StateProvider<bool>((ref) => false);

final webLastErrorProvider = StateProvider<String?>((ref) => null);

void resetWebRuntime(WidgetRef ref) {
  ref.read(webLoadProgressProvider.notifier).state = 0;
  ref.read(webLastErrorProvider.notifier).state = null;
}

/// Target URL for programmatic loads (deeplinks, tab bar, resets).
final navigationUrlProvider =
    StateProvider<String>((_) => AppUrls.home);

/// Bottom navigation index for the native shell.
final shellTabIndexProvider = StateProvider<int>((_) => 0);

/// Native routing targets — align with IA on medislash.in.
final shellTabsProvider = Provider<List<ShellTab>>(
  (_) => const [
    ShellTab(label: "Home", url: AppUrls.home),
    ShellTab(label: "Care hub", url: AppUrls.explore),
    ShellTab(label: "Account", url: AppUrls.account),
  ],
);

@immutable
final class ShellTab {
  const ShellTab({required this.label, required this.url});
  final String label;
  final String url;
}
