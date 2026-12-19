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
import '../../common/pending_feature_screen.dart';

class PlanDetailScreen extends ConsumerWidget {
  const PlanDetailScreen({super.key, required this.planId});

  final String planId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plans = ref.watch(plansProvider);
    final settings = ref.watch(publicSettingsProvider).valueOrNull;
    return Scaffold(
      appBar: AppBar(title: const Text('Detail paket')),
      body: plans.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) =>
            ErrorView(error: e, onRetry: () => ref.invalidate(plansProvider)),
        data: (list) {
          final matches = list.where((e) => e.id == planId);
          if (matches.isEmpty) {
            return const EmptyState(
              icon: Icons.search_off_rounded,
              title: 'Paket tidak ditemukan',
              message: 'Paket ini mungkin sudah tidak dijual.',
            );
          }
          final plan = matches.first;
          final canBuy = !plan.soldOut && (settings?.purchaseEnabled ?? true);
          return _Body(plan: plan, canBuy: canBuy);
        },
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.plan, required this.canBuy});

  final Plan plan;
  final bool canBuy;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Column(
      children: <Widget>[
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            children: <Widget>[
              GradientCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      plan.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      formatRupiah(plan.displayPrice),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'untuk ${plan.days} hari',
                      style: const TextStyle(color: Colors.white70),
                    ),
                    if (plan.onSale) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        '${plan.flash!.name}: hemat ${formatRupiah(plan.flash!.discount)}'
                        '${plan.flash!.endsAt != null ? ' - sampai ${formatDateTime(plan.flash!.endsAt!)}' : ''}',
                        style: const TextStyle(color: Colors.white),
                      ),
                    ],
                  ],
                ),
              ),
              const SectionHeader(title: 'Spesifikasi'),
              AppCard(
                child: Column(
                  children: <Widget>[
                    InfoRow(label: 'RAM', value: formatMemory(plan.ramMb)),
                    InfoRow(label: 'Disk', value: formatMemory(plan.diskMb)),
                    InfoRow(label: 'CPU', value: formatCpu(plan.cpuPercent)),
                    InfoRow(label: 'Masa aktif', value: '${plan.days} hari'),
                    if (plan.renewPrice != null)
                      InfoRow(
                        label: 'Harga perpanjang',
                        value: formatRupiah(plan.renewPrice!),
                      ),
                    if (plan.quotaRemaining != null)
                      InfoRow(
                        label: 'Stok tersisa',
                        value: '${plan.quotaRemaining}',
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Harga final (termasuk kode bonus) dihitung oleh server saat checkout.',
                style: TextStyle(fontSize: 12, color: p.textSecondary),
              ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: FilledButton(
              onPressed: canBuy
                  ? () => context.push(soonRoute('Checkout panel'))
                  : null,
              child: Text(plan.soldOut ? 'Stok habis' : 'Beli paket ini'),
            ),
          ),
        ),
      ],
    );
  }
}
