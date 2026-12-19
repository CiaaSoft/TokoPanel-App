import '../../../core/utils/json.dart';

/// Profil pengguna. Sengaja memakai whitelist field: data internal backend
/// (IP pendaftaran, device, API key, dsb.) tidak dibawa ke aplikasi.
class UserProfile {
  const UserProfile({
    required this.id,
    required this.name,
    required this.email,
    required this.balance,
    required this.role,
    required this.tier,
    required this.twofaEnabled,
    required this.waNumber,
    required this.waVerified,
    required this.referralCode,
    this.createdAt,
    this.deletionRequestedAt,
  });

  factory UserProfile.fromJson(Map<String, dynamic> j) => UserProfile(
        id: asString(j['id']),
        name: asString(j['name']),
        email: asString(j['email']),
        balance: asInt(j['balance']),
        role: asString(j['role'], 'user'),
        tier: asString(j['tier'], 'member').toLowerCase(),
        twofaEnabled: asBool(j['twofa_enabled']),
        waNumber: asString(j['wa_number']),
        waVerified: asBool(j['wa_verified']),
        referralCode: asString(j['referral_code']),
        createdAt: asDate(j['created_at']),
        deletionRequestedAt: asDate(j['deletion_requested_at']),
      );

  final String id;
  final String name;
  final String email;
  final int balance;
  final String role;
  final String tier;
  final bool twofaEnabled;
  final String waNumber;
  final bool waVerified;
  final String referralCode;
  final DateTime? createdAt;
  final DateTime? deletionRequestedAt;

  bool get isAdmin => role == 'admin';

  String get tierLabel => switch (tier) {
        'reseller' => 'Reseller',
        'vip' => 'VIP',
        _ => 'Member',
      };
}
