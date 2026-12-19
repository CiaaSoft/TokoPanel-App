import 'package:ciaatopup/core/router/app_router.dart';
import 'package:ciaatopup/features/auth/application/session_controller.dart';
import 'package:ciaatopup/features/auth/data/user_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final user =
      UserProfile.fromJson(<String, dynamic>{'id': 'u1', 'name': 'Budi'});

  test('sesi belum diketahui selalu ke splash', () {
    expect(redirectFor(const SessionUnknown(), '/home'), '/splash');
    expect(redirectFor(const SessionUnknown(), '/splash'), isNull);
  });

  test('belum login diarahkan ke login, rute auth dibiarkan', () {
    expect(redirectFor(const SessionLoggedOut(), '/home'), '/login');
    expect(redirectFor(const SessionLoggedOut(), '/servers/abc'), '/login');
    expect(redirectFor(const SessionLoggedOut(), '/login'), isNull);
    expect(redirectFor(const SessionLoggedOut(), '/register'), isNull);
    expect(redirectFor(const SessionLoggedOut(), '/forgot'), isNull);
  });

  test('sudah login tidak bisa membuka layar auth', () {
    expect(redirectFor(SessionActive(user), '/login'), '/home');
    expect(redirectFor(SessionActive(user), '/splash'), '/home');
    expect(redirectFor(SessionActive(user), '/store'), isNull);
    expect(redirectFor(SessionActive(user), '/notifications'), isNull);
  });
}
