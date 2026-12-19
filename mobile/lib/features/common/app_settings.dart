import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/utils/json.dart';

/// Pengaturan publik dari `GET /public/settings` (tanpa login).
class AppSettings {
  const AppSettings({
    this.purchaseEnabled = true,
    this.renewEnabled = true,
    this.purchaseMessage = '',
    this.renewMessage = '',
    this.captchaEnabled = false,
    this.captchaSiteKey = '',
    this.topupMin = 0,
    this.topupMax = 0,
  });

  factory AppSettings.fromJson(Map<String, dynamic> j) {
    final features = asMap(j['features']);
    final captcha = asMap(j['captcha']);
    final topup = asMap(j['topup']);
    return AppSettings(
      purchaseEnabled: asBool(features['purchase_enabled'], true),
      renewEnabled: asBool(features['renew_enabled'], true),
      purchaseMessage: asString(features['purchase_disabled_message']),
      renewMessage: asString(features['renew_disabled_message']),
      captchaEnabled: asBool(captcha['enabled']),
      captchaSiteKey: asString(captcha['site_key']),
      topupMin: asInt(topup['min_amount']),
      topupMax: asInt(topup['max_amount']),
    );
  }

  final bool purchaseEnabled;
  final bool renewEnabled;
  final String purchaseMessage;
  final String renewMessage;
  final bool captchaEnabled;
  final String captchaSiteKey;
  final int topupMin;
  final int topupMax;

  /// CAPTCHA wajib diselesaikan di aplikasi (aktif di server dan site key ada).
  bool get captchaRequired => captchaEnabled && captchaSiteKey.isNotEmpty;
}

class SettingsRepository {
  SettingsRepository(this._api);
  final ApiClient _api;

  Future<AppSettings> fetch() async =>
      AppSettings.fromJson(await _api.getMap('/public/settings', auth: false));
}

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(ref.watch(apiClientProvider)),
);

final publicSettingsProvider = FutureProvider<AppSettings>(
  (ref) => ref.watch(settingsRepositoryProvider).fetch(),
);
