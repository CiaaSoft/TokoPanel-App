import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/app_failure.dart';
import '../../../core/network/api_client.dart';
import '../../../core/providers.dart';
import '../../../core/utils/json.dart';
import '../../auth/application/session_controller.dart';
import 'panel_order.dart';

class ServerRepository {
  ServerRepository(this._api);
  final ApiClient _api;

  Future<List<PanelOrder>> orders() async {
    final res = await _api.request('GET', '/panel/orders', retry: true);
    final d = res.data;
    final raw = d is List ? d : (d is Map ? asList(d['items']) : null);
    if (raw == null) throw const ParseFailure();
    return raw
        .whereType<Map>()
        .map((e) => PanelOrder.fromJson(asMap(e)))
        .where((o) => o.id.isNotEmpty && o.status != 'deleted')
        .toList();
  }
}

final serverRepositoryProvider = Provider<ServerRepository>(
  (ref) => ServerRepository(ref.watch(apiClientProvider)),
);

final ordersProvider = FutureProvider<List<PanelOrder>>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(serverRepositoryProvider).orders();
});
