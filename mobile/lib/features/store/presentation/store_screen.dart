import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../shared/widgets/async_view.dart';
import '../../../shared/widgets/common.dart';
import '../../common/app_settings.dart';
import '../data/plan.dart';
import '../data/store_repository.dart';

class StoreScreen extends ConsumerWidget {
  const StoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plans = ref.watch(plansProvider);
    final settings = ref.watch(publicSettingsProvider).valueOrNull;
    final p = AppPalette.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Produk panel')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(plansProvider);
          ref.invalidate(publicSettingsProvider);
          await ref.read(plansProvider.future).catchError((_) => <Plan>[]);
        },
        child: AsyncValueView<List<Plan>>(
          value: plans,
          onRetry: () => ref.invalidate(plansProvider),
          data: (list) {
            if (list.isEmpty) {
              return ListView(
                children: const <Widget>[
                  SizedBox(height: 120),
                  EmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: 'Belum ada paket',
                    message: 'Paket panel belum tersedia saat ini.',
                  ),
                ],
              );
            }
            final closed = settings != null && !settings.purchaseEnabled;
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: <Widget>[
                if (closed)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      settings.purchaseMessage.isNotEmpty
                          ? settings.purchaseMessage
                          : 'Pembelian panel sedang ditutup sementara.',
                      style: TextStyle(color: p.textPrimary),
                    ),
                  ),
                for (final plan in list) ...<Widget>[
                  PlanCard(
                    plan: plan,
                    onTap: () => context.push('/store/plan/${plan.id}'),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class PlanCard extends StatelessWidget {
  const PlanCard({super.key, required this.plan, required this.onTap});

  final Plan plan;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  plan.name,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
              ),
              if (plan.soldOut)
                const StatusChip(label: 'Habis', color: AppColors.danger)
              else if (plan.onSale)
                const StatusChip(label: 'FLASH SALE', color: AppColors.warning),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _Spec(icon: Icons.memory_rounded, text: formatMemory(plan.ramMb)),
              _Spec(
                icon: Icons.storage_rounded,
                text: formatMemory(plan.diskMb),
              ),
              _Spec(
                icon: Icons.speed_rounded,
                text: 'CPU ${formatCpu(plan.cpuPercent)}',
              ),
              _Spec(icon: Icons.event_rounded, text: '${plan.days} hari'),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                formatRupiah(plan.displayPrice),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
              if (plan.onSale) ...<Widget>[
                const SizedBox(width: 8),
                Text(
                  formatRupiah(plan.price),
                  style: TextStyle(
                    decoration: TextDecoration.lineThrough,
                    color: p.textSecondary,
                  ),
                ),
              ],
              const Spacer(),
              if (plan.quotaRemaining != null && !plan.soldOut)
                Text(
                  'Sisa ${plan.quotaRemaining}',
                  style: TextStyle(fontSize: 12, color: p.textSecondary),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Spec extends StatelessWidget {
  const _Spec({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: p.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 15, color: p.textSecondary),
          const SizedBox(width: 6),
          Text(text, style: TextStyle(fontSize: 12.5, color: p.textPrimary)),
        ],
      ),
    );
  }
}
