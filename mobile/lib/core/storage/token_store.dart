import 'dart:math';

import '../network/session_tokens.dart';
import 'key_value_store.dart';

/// Menyimpan token sesi di penyimpanan aman dan menyimpan salinan di memori
/// supaya interceptor bisa membacanya tanpa menunggu I/O.
class TokenStore {
  TokenStore(this._kv);

  final KeyValueStore _kv;
  SessionTokens? _cache;

  static const _accessKey = 'session.access';
  static const _refreshKey = 'session.refresh';

  SessionTokens? get current => _cache;

  Future<SessionTokens?> load() async {
    final access = await _kv.read(_accessKey);
    if (access == null || access.isEmpty) {
      _cache = null;
      return null;
    }
    final refresh = await _kv.read(_refreshKey);
    _cache = SessionTokens(
      access: access,
      refresh: (refresh == null || refresh.isEmpty) ? null : refresh,
    );
    return _cache;
  }

  Future<void> save(SessionTokens tokens) async {
    _cache = tokens;
    await _kv.write(_accessKey, tokens.access);
    final refresh = tokens.refresh;
    if (refresh != null) {
      await _kv.write(_refreshKey, refresh);
    } else {
      await _kv.delete(_refreshKey);
    }
  }

  Future<void> clear() async {
    _cache = null;
    await _kv.delete(_accessKey);
    await _kv.delete(_refreshKey);
  }
}

/// ID perangkat acak yang persisten (dikirim sebagai `X-Device-Id` untuk
/// deteksi multi-akun di backend). Bukan data pribadi.
class DeviceIdStore {
  DeviceIdStore(this._kv);

  final KeyValueStore _kv;
  String? _cache;

  static const _key = 'device.id';

  Future<String> get() async {
    final cached = _cache;
    if (cached != null) return cached;
    final saved = await _kv.read(_key);
    if (saved != null && saved.length >= 8) {
      _cache = saved;
      return saved;
    }
    final rnd = Random.secure();
    final id = List<String>.generate(
      16,
      (_) => rnd.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    await _kv.write(_key, id);
    _cache = id;
    return id;
  }
}
