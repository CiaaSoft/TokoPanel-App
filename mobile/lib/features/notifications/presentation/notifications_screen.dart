import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../shared/widgets/async_view.dart';
import '../../../shared/widgets/common.dart';
import '../data/notifications.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(notificationsProvider);
    final unread = ref.watch(unreadCountProvider);
    final p = AppPalette.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifikasi'),
        actions: <Widget>[
          if (unread > 0)
            TextButton(
              onPressed: () =>
                  ref.read(notificationsProvider.notifier).markAllRead(),
              child: const Text('Tandai dibaca'),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(notificationsProvider);
          await ref
              .read(notificationsProvider.future)
              .catchError((_) => <AppNotification>[]);
        },
        child: AsyncValueView<List<AppNotification>>(
          value: value,
          onRetry: () => ref.invalidate(notificationsProvider),
          data: (items) {
            if (items.isEmpty) {
              return ListView(
                children: const <Widget>[
                  SizedBox(height: 120),
                  EmptyState(
                    icon: Icons.notifications_off_outlined,
                    title: 'Belum ada notifikasi',
                    message: 'Pengumuman dari admin akan muncul di sini.',
                  ),
                ],
              );
            }
            return ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final n = items[i];
                return AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          StatusChip(
                            label: n.pinned ? 'PENTING' : n.label,
                            color: n.pinned ? AppColors.warning : AppColors.sky,
                          ),
                          if (!n.read) ...<Widget>[
                            const SizedBox(width: 8),
                            const Icon(
                              Icons.circle,
                              size: 9,
                              color: AppColors.primary,
                            ),
                          ],
                          const Spacer(),
                          if (n.createdAt != null)
                            Text(
                              formatDate(n.createdAt!),
                              style: TextStyle(
                                fontSize: 12,
                                color: p.textSecondary,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        n.title,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: p.textPrimary,
                        ),
                      ),
                      if (n.body.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 6),
                        Text(
                          n.body,
                          style: TextStyle(
                            color: p.textSecondary,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
