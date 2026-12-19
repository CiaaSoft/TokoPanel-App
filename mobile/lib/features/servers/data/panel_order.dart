import '../../../core/utils/json.dart';

class PanelOrder {
  const PanelOrder({
    required this.id,
    required this.planName,
    required this.label,
    required this.username,
    required this.status,
    required this.price,
    required this.days,
    required this.vip,
    required this.hasClientKey,
    required this.autoRenew,
    required this.autoRestart,
    this.daysLeft,
    this.createdAt,
    this.expiresAt,
  });

  factory PanelOrder.fromJson(Map<String, dynamic> j) {
    final snap = asMap(j['plan_snapshot']);
    return PanelOrder(
      id: asString(j['id']),
      planName: asString(j['plan_name'], asString(snap['name'], 'Panel')),
      label: asString(j['server_label']),
      username: asString(j['panel_username']),
      status: asString(j['status'], 'active'),
      price: asInt(j['price']),
      days: asInt(j['days'], 30),
      vip: asInt(j['vip'], 1),
      hasClientKey: asBool(j['has_client_key']),
      autoRenew: asBool(j['auto_renew']),
      autoRestart: asBool(j['auto_restart']),
      daysLeft: asIntOrNull(j['days_left']),
      createdAt: asDate(j['created_at']),
      expiresAt: asDate(j['expires_at']),
    );
  }

  final String id;
  final String planName;
  final String label;
  final String username;
  final String status;
  final int price;
  final int days;
  final int vip;
  final bool hasClientKey;
  final bool autoRenew;
  final bool autoRestart;
  final int? daysLeft;
  final DateTime? createdAt;
  final DateTime? expiresAt;

  bool get isActive => status == 'active' || status == 'renewed';
  bool get isSuspended => status == 'suspended';

  /// Hari tersisa; dihitung dari `expires_at` bila server tidak mengirimnya.
  int? get remainingDays {
    if (daysLeft != null) return daysLeft;
    final e = expiresAt;
    if (e == null) return null;
    return e.difference(DateTime.now().toUtc()).inHours ~/ 24;
  }

  /// 0..1 untuk progress bar masa aktif.
  double get progress {
    final left = remainingDays;
    if (left == null || days <= 0) return 0;
    return (left / days).clamp(0.0, 1.0).toDouble();
  }

  String get title => label.isNotEmpty ? label : planName;

  String get statusLabel => switch (status) {
        'active' => 'Aktif',
        'suspended' => 'Ditangguhkan',
        'expired' => 'Kedaluwarsa',
        'cancelled' => 'Dibatalkan',
        _ => status.isEmpty ? '-' : status,
      };
}
