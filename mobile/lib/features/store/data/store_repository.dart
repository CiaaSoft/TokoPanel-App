import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/app_failure.dart';
import '../../../core/network/api_client.dart';
import '../../../core/providers.dart';
import '../../../core/utils/json.dart';
import 'plan.dart';

class StoreRepository {
  StoreRepository(this._api);
  final ApiClient _api;

  Future<List<Plan>> plans() async {
    final res = await _api.request('GET', '/plans', auth: false, retry: true);
    final d = res.data;
    // Backend: {"items": [...]} (list langsung juga diterima).
    final raw = d is List ? d : (d is Map ? asList(d['items']) : null);
    if (raw == null) throw const ParseFailure();
    return raw
        .whereType<Map>()
        .map((e) => Plan.fromJson(asMap(e)))
        .where((p) => p.id.isNotEmpty)
        .toList();
  }
}

final storeRepositoryProvider = Provider<StoreRepository>(
  (ref) => StoreRepository(ref.watch(apiClientProvider)),
);

final plansProvider = FutureProvider<List<Plan>>(
  (ref) => ref.watch(storeRepositoryProvider).plans(),
);
