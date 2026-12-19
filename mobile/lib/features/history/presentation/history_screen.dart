import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../shared/widgets/async_view.dart';
import '../../../shared/widgets/common.dart';
import '../data/history_repository.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  String _filter = 'all';

  static const _filters = <String, String>{
    'all': 'Semua',
    'order': 'Beli panel',
    'topup': 'Isi saldo',
    'renew': 'Perpanjang',
  };

  @override
  Widget build(BuildContext context) {
    final billing = ref.watch(billingProvider);
    final p = AppPalette.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(billingProvider);
          await ref.read(billingProvider.future).catchError(
                (_) => const Billing(
                  items: <BillingItem>[],
                  paidCount: 0,
                  paidTotal: 0,
                ),
              );
        },
        child: AsyncValueView<Billing>(
          value: billing,
          onRetry: () => ref.invalidate(billingProvider),
          data: (b) {
            final items = _filter == 'all'
                ? b.items
                : b.items.where((i) => i.kind == _filter).toList();
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: <Widget>[
                AppCard(
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Transaksi lunas',
                              style: TextStyle(color: p.textSecondary),
                            ),
                            Text(
                              '${b.paidCount}',
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Total nilai',
                              style: TextStyle(color: p.textSecondary),
                            ),
                            Text(
                              formatRupiah(b.paidTotal),
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: <Widget>[
                      for (final e in _filters.entries)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(e.value),
                            selected: _filter == e.key,
                            onSelected: (_) => setState(() => _filter = e.key),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 60),
                    child: EmptyState(
                      icon: Icons.receipt_long_outlined,
                      title: 'Belum ada transaksi',
                      message:
                          'Riwayat pembelian dan isi saldo akan muncul di sini.',
                    ),
                  )
                else
                  for (final i in items) ...<Widget>[
                    _BillingTile(item: i),
                    const SizedBox(height: 10),
                  ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _BillingTile extends StatelessWidget {
  const _BillingTile({required this.item});

  final BillingItem item;

  IconData get _icon => switch (item.kind) {
        'topup' => Icons.add_card_rounded,
        'order' => Icons.dns_rounded,
        'renew' => Icons.update_rounded,
        _ => Icons.receipt_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final color = item.isPaid
        ? AppColors.success
        : item.isPending
            ? AppColors.warning
            : AppColors.danger;
    return AppCard(
      child: Row(
        children: <Widget>[
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(_icon, color: AppColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${item.kindLabel}${item.createdAt != null ? '  -  ${formatDate(item.createdAt!)}' : ''}',
                  style: TextStyle(fontSize: 12, color: p.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                formatRupiah(item.amount),
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              StatusChip(label: item.statusLabel, color: color),
            ],
          ),
        ],
      ),
    );
  }
}
