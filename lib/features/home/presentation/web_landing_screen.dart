import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/location/selected_city_provider.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/features/book/data/book_providers.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';

String linkSlug(Object? text) => '${text ?? ''}'.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');

/// Website pages like `/doctors/cardiology-in-chennai`: picks the city, then opens the department.
final class WebLandingScreen extends ConsumerStatefulWidget {
  const WebLandingScreen({super.key, required this.slug});

  final String slug;

  @override
  ConsumerState<WebLandingScreen> createState() => _WebLandingScreenState();
}

final class _WebLandingScreenState extends ConsumerState<WebLandingScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _open());
  }

  Future<void> _open() async {
    final at = widget.slug.lastIndexOf('-in-');
    final speciality = at > 0 ? widget.slug.substring(0, at) : widget.slug;
    final cityName = at > 0 ? widget.slug.substring(at + 4) : '';
    var target = RoutePaths.doctors;
    try {
      if (cityName.isNotEmpty) {
        final cities = (await ref.read(apiClientProvider).get(ApiEndpoints.getCities)).listData;
        for (final c in cities) {
          if (linkSlug(c['title'] ?? c['name']) == cityName) {
            await ref.read(selectedCityProvider.notifier).setCity(SelectedCity.fromJson(c));
            break;
          }
        }
        ref.invalidate(departmentsProvider);
      }
      final departments = await ref.read(departmentsProvider.future);
      for (final d in departments) {
        if (linkSlug(d['title']) == speciality || '${d['seo_slug']}' == speciality || '${d['slug']}' == speciality) {
          target = '/department/${departmentRouteSegment(d)}';
          break;
        }
      }
    } catch (_) {}
    if (!mounted) return;
    context.go(RoutePaths.home);
    context.push(target);
  }

  @override
  Widget build(BuildContext context) => const DsScreen(title: 'Doctors', body: LoadingView());
}
