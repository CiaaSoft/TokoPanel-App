import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/app_failure.dart';
import '../../../core/network/api_client.dart';
import '../../../core/providers.dart';
import '../../../core/utils/json.dart';
import '../../auth/application/session_controller.dart';

/// Sumber notifikasi tahap awal: pengumuman admin (`/announcements`).
/// Antarmuka ini sengaja dipisah agar sumber FCM bisa ditambahkan nanti
/// tanpa mengubah layar.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.label,
    required this.pinned,
    required this.read,
    this.createdAt,
  });

  factory AppNotification.fromJson(
    Map<String, dynamic> j, {
    bool read = false,
  }) =>
      AppNotification(
        id: asString(j['id']),
        title: asString(j['title']),
        body: asString(j['body']),
        label: asString(j['label'], 'INFORMASI'),
        pinned: asBool(j['pinned']),
        read: read,
        createdAt: asDate(j['created_at']),
      );

  final String id;
  final String title;
  final String body;
  final String label;
  final bool pinned;
  final bool read;
  final DateTime? createdAt;

  AppNotification markRead() => AppNotification(
        id: id,
        title: title,
        body: body,
        label: label,
        pinned: pinned,
        read: true,
        createdAt: createdAt,
      );
}

class NotificationsRepository {
  NotificationsRepository(this._api);
  final ApiClient _api;

  Future<List<Map<String, dynamic>>> announcements() async {
    final res = await _api.request(
      'GET',
      '/announcements',
      auth: false,
      retry: true,
    );
    final d = res.data;
    final raw = d is List ? d : (d is Map ? asList(d['items']) : null);
    if (raw == null) throw const ParseFailure();
    return raw.whereType<Map>().map(asMap).toList();
  }
}

final notificationsRepositoryProvider = Provider<NotificationsRepository>(
  (ref) => NotificationsRepository(ref.watch(apiClientProvider)),
);

const _readKey = 'notifications.read';

class NotificationsController extends AsyncNotifier<List<AppNotification>> {
  @override
  Future<List<AppNotification>> build() async {
    ref.watch(currentUserIdProvider);
    final raw =
        await ref.watch(notificationsRepositoryProvider).announcements();
    final prefs = await ref.watch(sharedPrefsProvider.future);
    final read = (prefs.getStringList(_readKey) ?? const <String>[]).toSet();
    return raw
        .map(
          (j) => AppNotification.fromJson(
            j,
            read: read.contains(asString(j['id'])),
          ),
        )
        .where((n) => n.id.isNotEmpty)
        .toList();
  }

  Future<void> markAllRead() async {
    final current = state.valueOrNull;
    if (current == null) return;
    final prefs = await ref.read(sharedPrefsProvider.future);
    final ids = <String>{
      ...(prefs.getStringList(_readKey) ?? const <String>[]),
      ...current.map((n) => n.id),
    };
    await prefs.setStringList(_readKey, ids.toList());
    state = AsyncData(current.map((n) => n.markRead()).toList());
  }
}

final notificationsProvider =
    AsyncNotifierProvider<NotificationsController, List<AppNotification>>(
  NotificationsController.new,
);

final unreadCountProvider = Provider<int>((ref) {
  return ref
      .watch(notificationsProvider)
      .maybeWhen(data: (l) => l.where((n) => !n.read).length, orElse: () => 0);
});
