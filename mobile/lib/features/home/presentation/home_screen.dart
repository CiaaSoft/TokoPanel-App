import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../shared/widgets/common.dart';
import '../../../shared/widgets/skeleton.dart';
import '../../auth/application/session_controller.dart';
import '../../notifications/data/notifications.dart';
import '../../servers/data/panel_order.dart';
import '../../servers/data/server_repository.dart';
import '../data/home_repository.dart';
import '../../common/pending_feature_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(summaryProvider);
    ref.invalidate(ordersProvider);
    ref.invalidate(notificationsProvider);
    await Future.wait<Object?>(<Future<Object?>>[
      ref.read(summaryProvider.future),
      ref.read(ordersProvider.future).catchError((_) => <PanelOrder>[]),
    ]).catchError((_) => <Object?>[]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final user = session is SessionActive ? session.user : null;
    final summary = ref.watch(summaryProvider);
    final orders = ref.watch(ordersProvider);
    final unread = ref.watch(unreadCountProvider);
    final p = AppPalette.of(context);
    final firstName = (user?.name ?? '').trim().split(RegExp(r'\s+')).first;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Halo, ${firstName.isEmpty ? 'sobat' : firstName} 👋'),
            Text(
              'Selamat datang di CiaaTopUp',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: p.textSecondary,
              ),
            ),
          ],
        ),
        toolbarHeight: 68,
        actions: <Widget>[
          IconButton(
            tooltip: 'Notifikasi',
            onPressed: () => context.push('/notifications'),
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text('$unread'),
              child: const Icon(Icons.notifications_none_rounded),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _refresh(ref),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: <Widget>[
            _BalanceCard(
              summary: summary,
              fallbackBalance: user?.balance ?? 0,
              fallbackTier: user?.tierLabel ?? 'Member',
            ),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Expanded(
                  child: _QuickAction(
                    icon: Icons.add_card_rounded,
                    label: 'Isi saldo',
                    onTap: () => context.push(soonRoute('Isi saldo')),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _QuickAction(
                    icon: Icons.storefront_rounded,
                    label: 'Beli panel',
                    onTap: () => context.go('/store'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _QuickAction(
                    icon: Icons.confirmation_number_outlined,
                    label: 'Voucher',
                    onTap: () => context.push(soonRoute('Voucher')),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _QuickAction(
                    icon: Icons.support_agent_rounded,
                    label: 'Bantuan',
                    onTap: () => context.push(soonRoute('Bantuan')),
                  ),
                ),
              ],
            ),
            const SectionHeader(title: 'Server kamu'),
            orders.when(
              skipLoadingOnReload: true,
              loading: () => const SkeletonBox(height: 92, radius: 18),
              error: (e, _) => AppCard(
                child: Text(
                  'Gagal memuat server. Tarik layar ke bawah untuk mencoba lagi.',
                  style: TextStyle(color: p.textSecondary),
                ),
              ),
              data: (list) {
                if (list.isEmpty) {
                  return AppCard(
                    onTap: () => context.go('/store'),
                    child: Row(
                      children: <Widget>[
                        const Icon(
                          Icons.rocket_launch_rounded,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Belum ada server. Pilih paket pertamamu.',
                            style: TextStyle(color: p.textPrimary),
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded),
                      ],
                    ),
                  );
                }
                final active = list.where((o) => o.isActive).length;
                final soon = list.where((o) {
                  final d = o.remainingDays;
                  return o.isActive && d != null && d <= 3;
                }).toList();
                return Column(
                  children: <Widget>[
                    AppCard(
                      onTap: () => context.go('/servers'),
                      child: Row(
                        children: <Widget>[
                          const Icon(Icons.dns_rounded, color: AppColors.sky),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              '$active server aktif dari ${list.length}',
                              style: TextStyle(
                                color: p.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded),
                        ],
                      ),
                    ),
                    for (final o in soon) ...<Widget>[
                      const SizedBox(height: 10),
                      AppCard(
                        onTap: () => context.push('/servers/${o.id}'),
                        child: Row(
                          children: <Widget>[
                            const Icon(
                              Icons.schedule_rounded,
                              color: AppColors.warning,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                '${o.title}: ${relativeDays(o.remainingDays ?? 0)}',
                                style: TextStyle(color: p.textPrimary),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
            SectionHeader(
              title: 'Pengumuman',
              action: TextButton(
                onPressed: () => context.push('/notifications'),
                child: const Text('Lihat semua'),
              ),
            ),
            _AnnouncementsPreview(ref: ref),
          ],
        ),
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({
    required this.summary,
    required this.fallbackBalance,
    required this.fallbackTier,
  });

  final AsyncValue<HomeSummary> summary;
  final int fallbackBalance;
  final String fallbackTier;

  @override
  Widget build(BuildContext context) {
    final s = summary.valueOrNull;
    final balance = s?.balance ?? fallbackBalance;
    final tier = s?.tierLabel ?? fallbackTier;
    return GradientCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Text(
                'Saldo kamu',
                style: TextStyle(color: Colors.white70, fontSize: 14),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  tier,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            formatRupiah(balance),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 32,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (s != null) ...<Widget>[
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                _Stat(label: 'Pesanan', value: '${s.orders}'),
                _Stat(
                  label: 'Total belanja',
                  value: formatRupiah(s.totalSpent),
                ),
                _Stat(
                  label: 'Total isi saldo',
                  value: formatRupiah(s.totalTopup),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
      onTap: onTap,
      child: Column(
        children: <Widget>[
          Icon(icon, color: AppColors.primary),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: p.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _AnnouncementsPreview extends StatelessWidget {
  const _AnnouncementsPreview({required this.ref});

  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final value = ref.watch(notificationsProvider);
    return value.when(
      skipLoadingOnReload: true,
      loading: () => const SkeletonBox(height: 80, radius: 18),
      error: (e, _) => AppCard(
        child: Text(
          'Pengumuman tidak dapat dimuat saat ini.',
          style: TextStyle(color: p.textSecondary),
        ),
      ),
      data: (items) {
        if (items.isEmpty) {
          return AppCard(
            child: Text(
              'Belum ada pengumuman.',
              style: TextStyle(color: p.textSecondary),
            ),
          );
        }
        return Column(
          children: <Widget>[
            for (final n in items.take(3)) ...<Widget>[
              AppCard(
                onTap: () => context.push('/notifications'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        StatusChip(
                          label: n.pinned ? 'PENTING' : n.label,
                          color: n.pinned ? AppColors.warning : AppColors.sky,
                        ),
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
                    const SizedBox(height: 8),
                    Text(
                      n.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
        );
      },
    );
  }
}
