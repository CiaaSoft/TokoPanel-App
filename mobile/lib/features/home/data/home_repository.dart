import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/providers.dart';
import '../../../core/utils/json.dart';
import '../../auth/application/session_controller.dart';

class HomeSummary {
  const HomeSummary({
    required this.balance,
    required this.tier,
    required this.tierLabel,
    required this.orders,
    required this.successOrders,
    required this.totalSpent,
    required this.totalTopup,
  });

  factory HomeSummary.fromJson(Map<String, dynamic> j) => HomeSummary(
        balance: asInt(j['balance']),
        tier: asString(j['tier'], 'member'),
        tierLabel: asString(j['tier_label'], 'Member'),
        orders: asInt(j['orders']),
        successOrders: asInt(j['success_orders']),
        totalSpent: asInt(j['spend']),
        totalTopup: asInt(j['topup_total']),
      );

  final int balance;
  final String tier;
  final String tierLabel;
  final int orders;
  final int successOrders;
  final int totalSpent;
  final int totalTopup;
}

class HomeRepository {
  HomeRepository(this._api);
  final ApiClient _api;

  Future<HomeSummary> summary() async =>
      HomeSummary.fromJson(await _api.getMap('/me/summary'));
}

final homeRepositoryProvider = Provider<HomeRepository>(
  (ref) => HomeRepository(ref.watch(apiClientProvider)),
);

final summaryProvider = FutureProvider<HomeSummary>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(homeRepositoryProvider).summary();
});
