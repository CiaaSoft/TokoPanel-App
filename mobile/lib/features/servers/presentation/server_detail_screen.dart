import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/format.dart';
import '../../../shared/widgets/async_view.dart';
import '../../../shared/widgets/common.dart';
import '../data/server_repository.dart';
import 'servers_screen.dart';
import '../../common/pending_feature_screen.dart';

class ServerDetailScreen extends ConsumerWidget {
  const ServerDetailScreen({super.key, required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(ordersProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Detail server')),
      body: orders.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) =>
            ErrorView(error: e, onRetry: () => ref.invalidate(ordersProvider)),
        data: (list) {
          final matches = list.where((o) => o.id == orderId);
          if (matches.isEmpty) {
            return const EmptyState(
              icon: Icons.search_off_rounded,
              title: 'Server tidak ditemukan',
            );
          }
          final o = matches.first;
          final left = o.remainingDays;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: <Widget>[
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            o.title,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        StatusChip(label: o.statusLabel, color: statusColor(o)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    InfoRow(label: 'Paket', value: o.planName),
                    InfoRow(label: 'Username panel', value: o.username),
                    InfoRow(label: 'Panel', value: 'VIP ${o.vip}'),
                    InfoRow(
                      label: 'Sisa masa aktif',
                      value: left == null ? '-' : relativeDays(left),
                    ),
                    if (o.expiresAt != null)
                      InfoRow(
                        label: 'Berakhir',
                        value: formatDateTime(o.expiresAt!),
                      ),
                    if (o.createdAt != null)
                      InfoRow(label: 'Dibeli', value: formatDate(o.createdAt!)),
                    InfoRow(label: 'Harga', value: formatRupiah(o.price)),
                    InfoRow(
                      label: 'Perpanjang otomatis',
                      value: o.autoRenew ? 'Aktif' : 'Mati',
                    ),
                  ],
                ),
              ),
              const SectionHeader(title: 'Kelola'),
              OutlinedButton.icon(
                onPressed: () => context.push(soonRoute('Perpanjang server')),
                icon: const Icon(Icons.update_rounded),
                label: const Text('Perpanjang'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => context.push(soonRoute('Kontrol server')),
                icon: const Icon(Icons.power_settings_new_rounded),
                label: const Text('Start / Stop / Restart'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => context.push(soonRoute('Kredensial panel')),
                icon: const Icon(Icons.key_rounded),
                label: const Text('Lihat kredensial login'),
              ),
            ],
          );
        },
      ),
    );
  }
}
