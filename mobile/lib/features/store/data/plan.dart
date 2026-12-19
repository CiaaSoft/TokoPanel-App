import '../../../core/utils/json.dart';

class FlashSale {
  const FlashSale({
    required this.id,
    required this.name,
    required this.discount,
    required this.salePrice,
    this.endsAt,
    this.remaining,
  });

  factory FlashSale.fromJson(Map<String, dynamic> j) => FlashSale(
        id: asString(j['id']),
        name: asString(j['name'], 'Flash Sale'),
        discount: asInt(j['discount']),
        salePrice: asInt(j['sale_price']),
        endsAt: asDate(j['ends_at']),
        remaining: asIntOrNull(j['remaining']),
      );

  final String id;
  final String name;
  final int discount;
  final int salePrice;
  final DateTime? endsAt;
  final int? remaining;
}

class Plan {
  const Plan({
    required this.id,
    required this.type,
    required this.name,
    required this.ramMb,
    required this.diskMb,
    required this.cpuPercent,
    required this.days,
    required this.price,
    this.renewPrice,
    this.quotaRemaining,
    this.flash,
  });

  factory Plan.fromJson(Map<String, dynamic> j) {
    final flashRaw = j['flash'];
    return Plan(
      id: asString(j['id']),
      type: asString(j['type'], 'private'),
      name: asString(j['name']),
      ramMb: asInt(j['ram']),
      diskMb: asInt(j['disk']),
      cpuPercent: asInt(j['cpu']),
      days: asInt(j['days'], 30),
      price: asInt(j['price']),
      renewPrice: asIntOrNull(j['renew_price']),
      quotaRemaining: asIntOrNull(j['quota_remaining']),
      flash: flashRaw is Map ? FlashSale.fromJson(asMap(flashRaw)) : null,
    );
  }

  final String id;
  final String type;
  final String name;
  final int ramMb;
  final int diskMb;
  final int cpuPercent;
  final int days;
  final int price;
  final int? renewPrice;
  final int? quotaRemaining;
  final FlashSale? flash;

  /// Harga yang tampil. Harga final tetap dihitung server saat checkout.
  int get displayPrice => flash?.salePrice ?? price;

  bool get onSale => flash != null && flash!.salePrice < price;

  bool get soldOut => quotaRemaining != null && quotaRemaining! <= 0;
}
