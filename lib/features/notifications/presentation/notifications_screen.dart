import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:medislashapk/core/api/api_client.dart';
import 'package:medislashapk/core/api/api_endpoints.dart';
import 'package:medislashapk/core/auth/auth_providers.dart';
import 'package:medislashapk/core/routing/route_paths.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/shared/widgets/app_widgets.dart';
import 'package:medislashapk/shared/widgets/design/ds_screen.dart';
import 'package:medislashapk/shared/widgets/design/proto_icons.dart';
import 'package:medislashapk/shared/widgets/design/wash_page.dart';
import 'package:medislashapk/shared/widgets/network_media_image.dart';

final userNotificationsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final user = ref.watch(authStateProvider).user;
  if (user == null) return const [];
  final createdAt = (user.raw['created_at'] ?? '').toString().trim();
  if (createdAt.isEmpty) return const [];
  try {
    final res = await ref.read(apiClientProvider).get(
          ApiEndpoints.userNotifications('${user.id}', createdAt),
          auth: true,
        );
    if (!res.isSuccessful) return const [];
    return res.listData;
  } catch (_) {
    return const [];
  }
});

final notificationDotStatusProvider = FutureProvider<bool>((ref) async {
  final user = ref.watch(authStateProvider).user;
  if (user == null) return false;
  try {
    final res = await ref.read(apiClientProvider).get(
          ApiEndpoints.userNotificationSeenStatus('${user.id}'),
          auth: true,
        );
    if (!res.isSuccessful) return false;
    final data = res.mapData ?? {};
    final status = data['dot_status'];
    return status == true || status == 1 || status == '1';
  } catch (_) {
    return false;
  }
});

Future<void> markNotificationsSeen(WidgetRef ref) async {
  final user = ref.read(authStateProvider).user;
  if (user == null) return;
  try {
    await ref.read(apiClientProvider).post(
          ApiEndpoints.updateUser,
          auth: true,
          data: {
            'id': user.id,
            'notification_seen_at': true,
          },
        );
    ref.invalidate(notificationDotStatusProvider);
  } catch (_) {}
}

/// Server times are UTC and carry no zone.
DateTime? notificationTime(dynamic raw) {
  final text = raw?.toString().trim() ?? '';
  if (text.isEmpty || text == 'null') return null;
  final zoned = RegExp(r'(Z|[+-]\d{2}:?\d{2})$').hasMatch(text);
  return DateTime.tryParse(zoned ? text : '${text.replaceFirst(' ', 'T')}Z')?.toLocal();
}

({IconData icon, DsTone tone}) _kind(String text) {
  final t = text.toLowerCase();
  bool has(List<String> words) => words.any(t.contains);
  if (has(const ['report', 'result'])) return (icon: Icons.description_outlined, tone: DsTone.green);
  if (has(const ['wallet', 'money', 'payment', 'refund'])) return (icon: Icons.account_balance_wallet_outlined, tone: DsTone.blue);
  if (has(const ['prescription', 'medicine'])) return (icon: Icons.medication_outlined, tone: DsTone.green);
  if (has(const ['sample', 'lab ', 'test'])) return (icon: Icons.science_outlined, tone: DsTone.blue);
  if (has(const ['reminder'])) return (icon: Icons.schedule_rounded, tone: DsTone.blue);
  return (icon: Icons.notifications_outlined, tone: DsTone.blue);
}

final class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key, this.clock});

  /// Fixed time for tests.
  final DateTime? clock;

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

final class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  /// When the list was last opened; newer items carry a dot.
  DateTime? _seenAt;

  @override
  void initState() {
    super.initState();
    _seenAt = notificationTime(ref.read(authStateProvider).user?.raw['notification_seen_at']);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      markNotificationsSeen(ref);
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authStateProvider);
    void back() => dsGoBack(context);
    if (!auth.isLoggedIn) {
      return WashPage(
        title: 'Notifications',
        onBack: back,
        children: [
          const SizedBox(height: 70),
          DsMessage(
            icon: Icons.notifications_outlined,
            title: 'Log in to view notifications',
            child: DsButton('Log in', onPressed: () => context.push(RoutePaths.login)),
          ),
        ],
      );
    }

    final notifications = ref.watch(userNotificationsProvider);
    return WashPage(
      title: 'Notifications',
      onBack: back,
      body: notifications.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          message: e.toString(),
          onRetry: () => ref.invalidate(userNotificationsProvider),
        ),
        data: (items) {
          final now = widget.clock ?? DateTime.now();
          bool isToday(Map<String, dynamic> n) {
            final t = notificationTime(n['created_at']);
            return t != null && t.year == now.year && t.month == now.month && t.day == now.day;
          }

          final shown = items.take(50).toList();
          final today = shown.where(isToday).toList();
          final earlier = shown.where((n) => !isToday(n)).toList();
          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () async {
              ref.invalidate(userNotificationsProvider);
              ref.invalidate(notificationDotStatusProvider);
              await ref.read(userNotificationsProvider.future);
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, 28),
              children: [
                if (shown.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: DsMessage(icon: Icons.notifications_outlined, title: 'No notifications', message: 'You are all caught up.'),
                  ),
                if (today.isNotEmpty) ...[
                  const DsLabel('Today', top: 16),
                  for (final n in today) Listener(onPointerUp: (_) => markRead(n), child: _OpenRow(item: n, unread: _unread(n))),
                ],
                if (earlier.isNotEmpty) ...[
                  const DsLabel('Earlier', top: 17),
                  DsGroup(children: [for (final n in earlier) Listener(onPointerUp: (_) => markRead(n), child: _GroupRow(item: n, unread: _unread(n)))]),
                ],
                const SizedBox(height: 12),
                DsGroup(children: [
                  DsRow(
                    icon: Icons.notifications_outlined,
                    title: 'Notification settings',
                    subtitle: 'Reminders and offers',
                    onTap: () => openAppSettings(),
                  ),
                ]),
              ],
            ),
          );
        },
      ),
    );
  }

  final _opened = <String>{};

  /// Remembers on the server that this one was opened.
  void markRead(Map<String, dynamic> n) {
    final id = _field(n, 'id');
    if (id.isEmpty || !_unread(n)) return;
    setState(() => _opened.add(id));
    ref.read(apiClientProvider).post('user_notifications/$id/read', auth: true).ignore();
  }

  bool _unread(Map<String, dynamic> n) {
    if (_opened.contains(_field(n, 'id')) || n['is_read'] == true && _seenAt == null) return false;
    final seen = _seenAt;
    final at = notificationTime(n['created_at']);
    return seen != null && at != null && at.isAfter(seen);
  }
}

String _field(Map<String, dynamic> item, String key) {
  final v = item[key]?.toString().trim() ?? '';
  return v == 'null' ? '' : v;
}

Widget _leading(Map<String, dynamic> item, double size, Color? background) {
  final title = _field(item, 'title');
  final image = _field(item, 'image');
  final kind = _kind('$title ${_field(item, 'body')}');
  if (image.isNotEmpty) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.33),
      child: NetworkMediaImage(url: resolveMediaUrl(image), width: size, height: size, fit: BoxFit.cover, placeholderIcon: kind.icon),
    );
  }
  final tone = dsTone(kind.tone);
  return Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: background ?? tone.tint, borderRadius: BorderRadius.circular(size * 0.34)),
    child: Center(child: dsGlyph(kind.icon, size: size * 0.48, color: tone.ink, stroke: 1.7)),
  );
}

Widget _dot() => Semantics(
      label: 'Unread',
      child: Container(width: 7, height: 7, margin: const EdgeInsets.only(left: 10, right: 6), decoration: BoxDecoration(color: AppColors.primary, shape: BoxShape.circle)),
    );

/// Today's items: open rows with a large tile.
final class _OpenRow extends StatelessWidget {
  const _OpenRow({required this.item, required this.unread});

  final Map<String, dynamic> item;
  final bool unread;

  @override
  Widget build(BuildContext context) {
    final title = _field(item, 'title');
    final body = _field(item, 'body');
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 13),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
      child: Row(children: [
        _leading(item, 47, AppColors.surfaceSubtle),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (title.isNotEmpty) Text(title, style: TextStyle(color: AppColors.textPrimary, fontSize: 15.5, fontWeight: FontWeight.w700, letterSpacing: -0.25)),
            if (body.isNotEmpty) Text(body, style: TextStyle(color: AppColors.textMuted, fontSize: 13, height: 1.4)),
          ]),
        ),
        if (unread) _dot(),
      ]),
    );
  }
}

/// Older items, grouped on one card.
final class _GroupRow extends StatelessWidget {
  const _GroupRow({required this.item, required this.unread});

  final Map<String, dynamic> item;
  final bool unread;

  @override
  Widget build(BuildContext context) {
    final title = _field(item, 'title');
    final body = _field(item, 'body');
    final at = notificationTime(item['created_at']);
    final line = [body, if (at != null) DateFormat('d MMM').format(at)].where((e) => e.isNotEmpty).join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
      child: Row(children: [
        _leading(item, 34, null),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (title.isNotEmpty) Text(title, style: TextStyle(color: AppColors.textPrimary, fontSize: 15, fontWeight: FontWeight.w600)),
            if (line.isNotEmpty) Text(line, style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, height: 1.4)),
          ]),
        ),
        if (unread) _dot(),
      ]),
    );
  }
}
