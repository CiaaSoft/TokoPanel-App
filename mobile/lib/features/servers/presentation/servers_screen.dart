import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../shared/widgets/async_view.dart';
import '../../../shared/widgets/common.dart';
import '../data/panel_order.dart';
import '../data/server_repository.dart';

Color statusColor(PanelOrder o) {
  if (o.isActive) {
    final d = o.remainingDays;
    return (d != null && d <= 3) ? AppColors.warning : AppColors.success;
  }
  if (o.isSuspended) return AppColors.danger;
  return AppColors.warning;
}

class ServersScreen extends ConsumerWidget {
  const ServersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(ordersProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Server saya')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(ordersProvider);
          await ref
              .read(ordersProvider.future)
              .catchError((_) => <PanelOrder>[]);
        },
        child: AsyncValueView<List<PanelOrder>>(
          value: orders,
          onRetry: () => ref.invalidate(ordersProvider),
          data: (list) {
            if (list.isEmpty) {
              return ListView(
                children: <Widget>[
                  const SizedBox(height: 100),
                  EmptyState(
                    icon: Icons.dns_outlined,
                    title: 'Belum ada server',
                    message: 'Server yang kamu beli akan muncul di sini.',
                    action: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(180, 46),
                      ),
                      onPressed: () => context.go('/store'),
                      child: const Text('Lihat produk'),
                    ),
                  ),
                ],
              );
            }
            return ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, i) => _ServerCard(order: list[i]),
            );
          },
        ),
      ),
    );
  }
}

class _ServerCard extends StatelessWidget {
  const _ServerCard({required this.order});

  final PanelOrder order;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final color = statusColor(order);
    final left = order.remainingDays;
    return AppCard(
      onTap: () => context.push('/servers/${order.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  order.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
              ),
              StatusChip(label: order.statusLabel, color: color),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${order.planName}  -  ${order.username}',
            style: TextStyle(color: p.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: order.progress,
              minHeight: 8,
              color: color,
              backgroundColor: p.border,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Text(
                left == null ? '-' : relativeDays(left),
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              const Spacer(),
              if (order.expiresAt != null)
                Text(
                  formatDate(order.expiresAt!),
                  style: TextStyle(color: p.textSecondary, fontSize: 12),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
