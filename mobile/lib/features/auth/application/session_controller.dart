import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/app_failure.dart';
import '../../../core/providers.dart';
import '../data/auth_repository.dart';
import '../data/user_profile.dart';

sealed class SessionState {
  const SessionState();
}

/// Sedang memeriksa token tersimpan (splash).
final class SessionUnknown extends SessionState {
  const SessionUnknown();
}

/// Tidak bisa memastikan sesi (offline / server sibuk) padahal token ada.
final class SessionUnavailable extends SessionState {
  const SessionUnavailable(this.failure);
  final AppFailure failure;
}

final class SessionLoggedOut extends SessionState {
  const SessionLoggedOut({this.notice});
  final String? notice;
}

final class SessionActive extends SessionState {
  const SessionActive(this.user);
  final UserProfile user;
}

class SessionController extends Notifier<SessionState> {
  StreamSubscription<void>? _sub;

  @override
  SessionState build() {
    final api = ref.read(apiClientProvider);
    _sub = api.onUnauthorized.listen((_) => expire());
    ref.onDispose(() => _sub?.cancel());
    Future<void>.microtask(bootstrap);
    return const SessionUnknown();
  }

  AuthRepository get _repo => ref.read(authRepositoryProvider);

  Future<void> bootstrap() async {
    state = const SessionUnknown();
    final tokens = ref.read(tokenStoreProvider);
    final minSplash = Future<void>.delayed(const Duration(milliseconds: 900));
    SessionState next = const SessionLoggedOut();
    try {
      final saved = await tokens.load();
      if (saved != null) {
        next = SessionActive(await _repo.me());
      }
    } on UnauthorizedFailure {
      await tokens.clear();
      next = const SessionLoggedOut(
        notice: 'Sesi berakhir. Silakan masuk lagi.',
      );
    } on NetworkFailure catch (f) {
      next = SessionUnavailable(f);
    } on ServerFailure catch (f) {
      next = SessionUnavailable(f);
    } on AppFailure catch (f) {
      await tokens.clear();
      next = SessionLoggedOut(notice: f.message);
    }
    await minSplash;
    state = next;
  }

  Future<LoginResult> login({
    required String email,
    required String password,
    String? captcha,
  }) async {
    final result = await _repo.login(
      email: email,
      password: password,
      captcha: captcha,
    );
    if (result is LoginSuccess) state = SessionActive(result.user);
    return result;
  }

  Future<RegisterResult> register({
    required String name,
    required String email,
    required String password,
    String? referral,
    String? captcha,
  }) async {
    final result = await _repo.register(
      name: name,
      email: email,
      password: password,
      referral: referral,
      captcha: captcha,
    );
    if (result is RegisterSuccess) state = SessionActive(result.user);
    return result;
  }

  Future<void> verifyEmailOtp({
    required String email,
    required String code,
  }) async {
    final user = await _repo.verifyEmailOtp(email: email, code: code);
    state = SessionActive(user);
  }

  Future<void> verifyTwoFactor({
    required String email,
    required String code,
  }) async {
    final user = await _repo.verifyTwoFactor(email: email, code: code);
    state = SessionActive(user);
  }

  Future<void> resetPassword({
    required String email,
    required String code,
    required String password,
  }) async {
    final user = await _repo.resetPassword(
      email: email,
      code: code,
      password: password,
    );
    state = SessionActive(user);
  }

  /// Menyegarkan profil (mis. setelah saldo berubah). Gagal = diam.
  Future<void> refreshUser() async {
    if (state is! SessionActive) return;
    try {
      state = SessionActive(await _repo.me());
    } on AppFailure {
      // biarkan data lama
    }
  }

  Future<void> logout() async {
    await _repo.logout();
    state = const SessionLoggedOut();
  }

  /// Dipanggil saat server menolak token (401) ketika sesi aktif.
  Future<void> expire() async {
    if (state is! SessionActive) return;
    await ref.read(tokenStoreProvider).clear();
    state = const SessionLoggedOut(
      notice: 'Sesi berakhir. Silakan masuk lagi.',
    );
  }
}

final sessionProvider = NotifierProvider<SessionController, SessionState>(
  SessionController.new,
);

/// ID pengguna aktif; provider data per-user memantau ini supaya otomatis
/// dimuat ulang saat berganti akun / logout.
final currentUserIdProvider = Provider<String?>((ref) {
  final s = ref.watch(sessionProvider);
  return s is SessionActive ? s.user.id : null;
});
