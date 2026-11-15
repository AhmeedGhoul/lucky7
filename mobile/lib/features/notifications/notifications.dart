import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/api/providers.dart';
import '../../core/l10n/l10n.dart';
import '../../core/layout/breakpoints.dart';
import '../../core/push/phone_notifications.dart';
import '../../core/router/routes.dart';
import '../../core/theme/theme_context.dart';
import '../../core/theme/tokens/dimens.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/one_line_label.dart';
import '../../core/widgets/states.dart';

/// Spec §14.3: one in-app notification, computed by the server from the current data.
/// It disappears by itself when the situation is fixed (the month paid, the To-Do done…).
class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.severity,
    required this.title,
    required this.body,
    required this.target,
  });

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
    id: j['id'] as String,
    kind: j['kind'] as String,
    severity: j['severity'] as String,
    title: j['title'] as String,
    body: j['body'] as String,
    target: (j['target'] as Map<String, dynamic>?) ?? const {},
  );

  final String id;
  final String kind;

  /// alert / warning / info.
  final String severity;
  final String title;
  final String body;
  final Map<String, dynamic> target;

  /// Where tapping it goes in the app.
  String? get route => switch (target['screen']) {
    'approvals' => Routes.approvals,
    'nationalCommittee' => Routes.nationalCommitteeMonth(
      target['month'] as String,
    ),
    'todo' => Routes.todo(target['id'] as String),
    'todos' => Routes.todos,
    'operations' => Routes.operations,
    'participant' => Routes.participant(target['id'] as String),
    'budget' => Routes.budget,
    'transactions' => Routes.transactions,
    'people' => Routes.people,
    'conflicts' => Routes.conflicts,
    _ => null,
  };
}

class NotificationList {
  const NotificationList(this.items, this.urgent);
  final List<AppNotification> items;

  /// Alerts and warnings (not the info ones): the badge on Home.
  final int urgent;
}

class NotificationsApi {
  NotificationsApi(this._dio);
  final Dio _dio;

  Future<NotificationList> list() => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>>('/notifications');
    return NotificationList([
      for (final n in res.data!['items'] as List<dynamic>)
        AppNotification.fromJson(n as Map<String, dynamic>),
    ], res.data!['urgent'] as int? ?? 0);
  });
}

final notificationsApiProvider = Provider<NotificationsApi>(
  (ref) => NotificationsApi(ref.watch(dioProvider)),
);

final notificationsProvider = FutureProvider.autoDispose<NotificationList>((
  ref,
) async {
  final list = await ref.watch(notificationsApiProvider).list();
  // Anything new and urgent also pops up on the phone (V24).
  unawaited(ref.read(phoneAlertsProvider).announce(list.items));
  return list;
});

/// The bell in Home's app bar, with the number of alerts and warnings.
class NotificationsButton extends ConsumerWidget {
  const NotificationsButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(notificationsProvider).value;
    final count = list?.items.length ?? 0;
    final urgent = list?.urgent ?? 0;
    return IconButton(
      key: const Key('notifications-open'),
      tooltip: context.l10n.notifTitle,
      icon: Badge(
        isLabelVisible: count > 0,
        backgroundColor: urgent > 0 ? null : context.colors.textSecondary,
        label: Text('$count'),
        child: Icon(
          count > 0
              ? Icons.notifications_active_outlined
              : Icons.notifications_none,
        ),
      ),
      onPressed: () => context.push(Routes.notifications),
    );
  }
}

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final async = ref.watch(notificationsProvider);
    return Scaffold(
      appBar: AppBar(title: AppBarTitle(l10n.notifTitle)),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(notificationsProvider);
            await ref.read(notificationsProvider.future);
          },
          child: async.when(
            loading: () => const SkeletonList(count: 4),
            error: (e, _) => ErrorState(
              error: e,
              onRetry: () => ref.invalidate(notificationsProvider),
            ),
            data: (list) => list.items.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      SizedBox(
                        height: 360,
                        child: EmptyState(
                          icon: Icons.notifications_none,
                          title: l10n.notifEmptyTitle,
                          message: l10n.notifEmptyBody,
                        ),
                      ),
                    ],
                  )
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      context.gutter,
                      Space.sm,
                      context.gutter,
                      Space.xl + MediaQuery.paddingOf(context).bottom,
                    ),
                    itemCount: list.items.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: Space.sm),
                    itemBuilder: (context, i) =>
                        NotificationCard(list.items[i]),
                  ),
          ),
        ),
      ),
    );
  }
}

class NotificationCard extends StatelessWidget {
  const NotificationCard(this.n, {super.key});
  final AppNotification n;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (icon, color) = switch (n.severity) {
      'alert' => (Icons.error_outline, c.error),
      'warning' => (Icons.warning_amber_outlined, c.warning),
      _ => (Icons.info_outline, c.brand),
    };
    final route = n.route;
    return AppCard(
      key: Key('notif-${n.id}'),
      // go, not push: the target may be in another tab (pushing it here breaks the tab stack).
      onTap: route == null ? null : () => context.go(route),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: Space.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(n.title, style: context.text.titleSmall),
                const SizedBox(height: Space.xxs),
                Text(
                  n.body,
                  style: context.text.bodySmall?.copyWith(
                    color: c.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (route != null) const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}
