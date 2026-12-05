import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/features/book/presentation/appointment_screens.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';

/// Checks the patient in and returns `token_no` and `ahead`. Safe to repeat: the number stays the same.
final checkInProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, String>((ref, appointmentId) async {
  final res = await ref.read(apiClientProvider).post('patient/appointments/$appointmentId/check-in', auth: true);
  final data = res.mapData;
  if (!res.isSuccessful || data == null) throw ApiException(res.message ?? 'Check in is not available right now. Please use the front desk.');
  return data;
});

/// True on the day of a confirmed hospital visit (Indian time).
bool canCheckIn(Map<String, dynamic> appt, DateTime now) {
  final type = appt['type']?.toString().toLowerCase() ?? '';
  if (appt['status']?.toString().toLowerCase() != 'confirmed' || type.contains('video') || type.contains('zoom') || type.contains('home')) return false;
  final today = now.toUtc().add(const Duration(hours: 5, minutes: 30));
  final date = DateTime.tryParse(appt['date']?.toString() ?? '');
  return date != null && date.year == today.year && date.month == today.month && date.day == today.day;
}

final class CheckInScreen extends ConsumerWidget {
  const CheckInScreen({super.key, required this.appointmentId});

  final String appointmentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(checkInProvider(appointmentId));
    void done() {
      ref.invalidate(appointmentDetailProvider(appointmentId));
      context.canPop() ? context.pop() : context.go(RoutePaths.home);
    }

    return result.when(
      loading: () => const DsScreen(title: 'Check in', body: LoadingView(message: 'Checking you in…')),
      error: (e, _) => DsScreen(title: 'Check in', body: ErrorStateView(message: e.toString(), onRetry: () => ref.invalidate(checkInProvider(appointmentId)))),
      data: (data) {
        final token = int.tryParse('${data['token_no'] ?? ''}');
        final ahead = int.tryParse('${data['ahead'] ?? ''}') ?? 0;
        return DsScreen(
          title: 'Check in',
          onRefresh: () async => ref.invalidate(checkInProvider(appointmentId)),
          bottom: Column(mainAxisSize: MainAxisSize.min, children: [
            TextButton(onPressed: () => context.push('/appointment-success/$appointmentId'), child: const Text('Show visit pass')),
            DsButton('Done', kind: DsButtonKind.success, onPressed: done),
          ]),
          children: [
            const SizedBox(height: 60),
            DsMessage(
              title: "You're checked in",
              message: 'Show this at the front desk.',
              child: DsCodeBox(
                label: 'Token',
                code: token == null ? '—' : '$token',
                note: token == null ? 'Ask the front desk for your number' : (ahead == 0 ? 'No one is ahead of you' : '$ahead ahead of you'),
              ),
            ),
          ],
        );
      },
    );
  }
}
