import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/location/selected_city_provider.dart';

export 'package:medislashapk/features/account/presentation/vitals_screen.dart';

final platformQuestionsProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  ref.watch(authStateProvider.select((s) => s.user?.id));
  final res = await ref.read(apiClientProvider).get(ApiEndpoints.myPlatformQuestions, auth: true);
  return res.listData;
});

final platformQuestionThreadProvider =
    FutureProvider.autoDispose.family<Map<String, dynamic>, String>((ref, threadId) async {
  ref.watch(authStateProvider.select((s) => s.user?.id));
  final res = await ref.read(apiClientProvider).get('${ApiEndpoints.platformQuestionThread}/$threadId', auth: true);
  return res.mapData ?? {};
});

final activeDepartmentsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final city = ref.watch(selectedCityProvider);
  final res = await ref.read(apiClientProvider).get(
        ApiEndpoints.getDepartmentsActive,
        query: {'city_id': '${city.id}'},
      );
  return res.listData;
});
