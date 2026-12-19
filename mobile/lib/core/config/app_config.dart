/// Konfigurasi non-rahasia aplikasi. Tidak ada secret di sini.
///
/// Base URL bisa diganti saat build:
/// `flutter build apk --dart-define=API_BASE_URL=https://staging.example.com`
class AppConfig {
  const AppConfig._();

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://tokopanel.ciaatopup.com',
  );

  static const String appName = 'CiaaTopUp';
  static const String appVersion = '0.3.0';

  /// Root semua endpoint backend (`.../api`).
  static String get apiRoot {
    final trimmed = apiBaseUrl.replaceAll(RegExp(r'/+$'), '');
    return '$trimmed/api';
  }
}
