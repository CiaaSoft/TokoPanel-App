import 'package:ciaatopup/core/error/app_failure.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('extractDetail membaca string dan daftar validasi', () {
    expect(extractDetail(<String, dynamic>{'detail': 'Email sudah terdaftar'}),
        'Email sudah terdaftar');
    expect(
      extractDetail(<String, dynamic>{
        'detail': <dynamic>[
          <String, dynamic>{'msg': 'Field wajib'},
          <String, dynamic>{'msg': 'Terlalu pendek'},
        ],
      }),
      'Field wajib. Terlalu pendek',
    );
    expect(extractDetail('<html>bad gateway</html>'), isNull);
    expect(extractDetail(null), isNull);
  });

  test('pemetaan status HTTP', () {
    expect(failureFromResponse(401, null), isA<UnauthorizedFailure>());
    expect(
        failureFromResponse(
            403, <String, dynamic>{'detail': 'Akun ditangguhkan'}).message,
        'Akun ditangguhkan');
    expect(failureFromResponse(404, null), isA<NotFoundFailure>());
    expect(failureFromResponse(422, null), isA<ValidationFailure>());
    expect(failureFromResponse(429, null), isA<RateLimitFailure>());
    final s = failureFromResponse(503, null);
    expect(s, isA<ServerFailure>());
    expect(s.statusCode, 503);
    expect(failureFromResponse(418, null), isA<UnknownFailure>());
  });
}
