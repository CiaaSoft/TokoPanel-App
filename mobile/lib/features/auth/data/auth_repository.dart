import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/app_failure.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/session_tokens.dart';
import '../../../core/providers.dart';
import '../../../core/storage/token_store.dart';
import '../../../core/utils/json.dart';
import 'user_profile.dart';

sealed class LoginResult {
  const LoginResult();
}

final class LoginSuccess extends LoginResult {
  const LoginSuccess(this.user);
  final UserProfile user;
}

final class LoginNeedsTwoFactor extends LoginResult {
  const LoginNeedsTwoFactor(this.email);
  final String email;
}

final class LoginNeedsEmailVerification extends LoginResult {
  const LoginNeedsEmailVerification(this.email);
  final String email;
}

sealed class RegisterResult {
  const RegisterResult();
}

final class RegisterNeedsVerification extends RegisterResult {
  const RegisterNeedsVerification(this.email);
  final String email;
}

final class RegisterSuccess extends RegisterResult {
  const RegisterSuccess(this.user);
  final UserProfile user;
}

class AuthRepository {
  AuthRepository(this._api, this._tokens);

  final ApiClient _api;
  final TokenStore _tokens;

  static String _normEmail(String e) => e.trim().toLowerCase();

  Map<String, dynamic> _body(Response<dynamic> res) {
    final d = res.data;
    if (d is Map) return asMap(d);
    throw const ParseFailure();
  }

  /// Menyimpan token dari respons login. Memakai body `tokens` bila ada,
  /// jika tidak, membaca header `Set-Cookie` (perilaku backend saat ini).
  Future<void> _captureTokens(Response<dynamic> res) async {
    final t = tokensFromBody(res.data) ??
        tokensFromSetCookie(res.headers['set-cookie']);
    if (t == null) {
      throw const ParseFailure(
        'Sesi masuk tidak diterima dari server. Coba lagi.',
      );
    }
    await _tokens.save(t);
  }

  Future<LoginResult> login({
    required String email,
    required String password,
    String? captcha,
  }) async {
    final mail = _normEmail(email);
    try {
      final res = await _api.request(
        'POST',
        '/auth/login',
        auth: false,
        data: <String, dynamic>{
          'email': mail,
          'password': password,
          if (captcha != null && captcha.isNotEmpty) 'captcha': captcha,
        },
      );
      final body = _body(res);
      if (asBool(body['twofa_required'])) {
        return LoginNeedsTwoFactor(asString(body['email'], mail));
      }
      await _captureTokens(res);
      return LoginSuccess(UserProfile.fromJson(asMap(body['user'])));
    } on ForbiddenFailure catch (f) {
      // Backend membalas 403 "Email belum diverifikasi" untuk akun baru.
      if (f.message.toLowerCase().contains('belum diverifikasi')) {
        try {
          await resendOtp(mail);
        } on AppFailure {
          // cooldown kirim ulang: user tetap diarahkan ke layar kode
        }
        return LoginNeedsEmailVerification(mail);
      }
      rethrow;
    }
  }

  Future<UserProfile> verifyTwoFactor({
    required String email,
    required String code,
  }) async {
    final res = await _api.request(
      'POST',
      '/auth/login/verify-2fa',
      auth: false,
      data: <String, dynamic>{'email': _normEmail(email), 'code': code.trim()},
    );
    await _captureTokens(res);
    return UserProfile.fromJson(asMap(_body(res)['user']));
  }

  Future<RegisterResult> register({
    required String name,
    required String email,
    required String password,
    String? referral,
    String? captcha,
  }) async {
    final mail = _normEmail(email);
    final res = await _api.request(
      'POST',
      '/auth/register',
      auth: false,
      data: <String, dynamic>{
        'name': name.trim(),
        'email': mail,
        'password': password,
        if (referral != null && referral.trim().isNotEmpty)
          'ref': referral.trim(),
        if (captcha != null && captcha.isNotEmpty) 'captcha': captcha,
      },
    );
    final body = _body(res);
    if (asBool(body['needs_verification'])) {
      return RegisterNeedsVerification(asString(body['email'], mail));
    }
    await _captureTokens(res);
    return RegisterSuccess(UserProfile.fromJson(asMap(body['user'])));
  }

  Future<UserProfile> verifyEmailOtp({
    required String email,
    required String code,
  }) async {
    final res = await _api.request(
      'POST',
      '/auth/verify-otp',
      auth: false,
      data: <String, dynamic>{'email': _normEmail(email), 'code': code.trim()},
    );
    await _captureTokens(res);
    return UserProfile.fromJson(asMap(_body(res)['user']));
  }

  /// Mengembalikan jeda (detik) sebelum boleh kirim ulang.
  Future<int> resendOtp(String email) async {
    final body = await _api.postMap(
      '/auth/resend-otp',
      auth: false,
      data: <String, dynamic>{'email': _normEmail(email)},
    );
    return asInt(body['cooldown'], 60);
  }

  Future<int> forgotPassword(String email, {String? captcha}) async {
    final body = await _api.postMap(
      '/auth/forgot-password',
      auth: false,
      data: <String, dynamic>{
        'email': _normEmail(email),
        if (captcha != null && captcha.isNotEmpty) 'captcha': captcha,
      },
    );
    return asInt(body['cooldown'], 60);
  }

  Future<UserProfile> resetPassword({
    required String email,
    required String code,
    required String password,
  }) async {
    final res = await _api.request(
      'POST',
      '/auth/reset-password',
      auth: false,
      data: <String, dynamic>{
        'email': _normEmail(email),
        'code': code.trim(),
        'password': password,
      },
    );
    await _captureTokens(res);
    return UserProfile.fromJson(asMap(_body(res)['user']));
  }

  Future<UserProfile> me() async =>
      UserProfile.fromJson(await _api.getMap('/auth/me'));

  /// Logout: beri tahu server (best effort), lalu SELALU hapus token lokal.
  Future<void> logout() async {
    try {
      await _api.request('POST', '/auth/logout');
    } on AppFailure {
      // jaringan putus: token lokal tetap dihapus
    } finally {
      await _tokens.clear();
    }
  }
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(
    ref.watch(apiClientProvider),
    ref.watch(tokenStoreProvider),
  ),
);
