import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/providers.dart';
import '../../../core/utils/json.dart';
import '../../auth/application/session_controller.dart';

class BillingItem {
  const BillingItem({
    required this.kind,
    required this.id,
    required this.title,
    required this.amount,
    required this.status,
    this.createdAt,
  });

  factory BillingItem.fromJson(Map<String, dynamic> j) => BillingItem(
        kind: asString(j['kind']),
        id: asString(j['id']),
        title: asString(j['title'], 'Transaksi'),
        amount: asInt(j['amount']),
        status: asString(j['status']),
        createdAt: asDate(j['created_at']),
      );

  final String kind;
  final String id;
  final String title;
  final int amount;
  final String status;
  final DateTime? createdAt;

  bool get isPaid => status == 'paid' || status == 'active';
  bool get isPending => status == 'pending';

  String get kindLabel => switch (kind) {
        'topup' => 'Isi saldo',
        'order' => 'Beli panel',
        'renew' => 'Perpanjang',
        _ => 'Transaksi',
      };

  String get statusLabel => switch (status) {
        'paid' => 'Lunas',
        'active' => 'Aktif',
        'pending' => 'Menunggu',
        'expired' => 'Kedaluwarsa',
        'cancelled' => 'Dibatalkan',
        'failed' => 'Gagal',
        _ => status.isEmpty ? '-' : status,
      };
}

class Billing {
  const Billing({
    required this.items,
    required this.paidCount,
    required this.paidTotal,
  });

  factory Billing.fromJson(Map<String, dynamic> j) => Billing(
        items: asList(j['items'])
            .whereType<Map>()
            .map((e) => BillingItem.fromJson(asMap(e)))
            .toList(),
        paidCount: asInt(j['paid_count']),
        paidTotal: asInt(j['paid_total']),
      );

  final List<BillingItem> items;
  final int paidCount;
  final int paidTotal;
}

class HistoryRepository {
  HistoryRepository(this._api);
  final ApiClient _api;

  Future<Billing> billing() async =>
      Billing.fromJson(await _api.getMap('/billing'));
}

final historyRepositoryProvider = Provider<HistoryRepository>(
  (ref) => HistoryRepository(ref.watch(apiClientProvider)),
);

final billingProvider = FutureProvider<Billing>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(historyRepositoryProvider).billing();
});
