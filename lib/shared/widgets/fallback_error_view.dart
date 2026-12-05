import "package:flutter/material.dart";

import "package:medislashapk/core/constants/app_strings.dart";

/// Lightweight inline recovery surface for transient Web failures.
final class FallbackErrorView extends StatelessWidget {
  const FallbackErrorView({
    super.key,
    required this.message,
    this.onRetry,
  });

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surface,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.wifi_find_rounded, size: 54, color: cs.primary),
              const SizedBox(height: 18),
              Text(
                AppStrings.loadErrorTitle,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 28),
              FilledButton.tonalIcon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: Text(AppStrings.retry.toUpperCase()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
