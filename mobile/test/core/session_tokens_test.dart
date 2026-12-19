import 'package:ciaatopup/core/network/session_tokens.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('token dari header Set-Cookie', () {
    final t = tokensFromSetCookie(<String>[
      'access_token=aaa.bbb.ccc; Path=/; HttpOnly; Secure; SameSite=None; Max-Age=43200',
      'refresh_token=ddd.eee.fff; Path=/; HttpOnly; Secure; SameSite=None',
    ]);
    expect(t, isNotNull);
    expect(t!.access, 'aaa.bbb.ccc');
    expect(t.refresh, 'ddd.eee.fff');
  });

  test('cookie digabung dalam satu header tetap terbaca', () {
    final t = tokensFromSetCookie(<String>[
      'access_token=x1; Path=/, refresh_token=y2; Path=/',
    ]);
    expect(t!.access, 'x1');
    expect(t.refresh, 'y2');
  });

  test('cookie dihapus (logout) diabaikan', () {
    expect(
      tokensFromSetCookie(<String>['access_token=""; Max-Age=0; Path=/']),
      isNull,
    );
    expect(tokensFromSetCookie(null), isNull);
    expect(tokensFromSetCookie(<String>[]), isNull);
  });

  test('token dari body', () {
    final t = tokensFromBody(<String, dynamic>{
      'user': <String, dynamic>{},
      'tokens': <String, dynamic>{'access_token': 'A', 'refresh_token': 'R'},
    });
    expect(t!.access, 'A');
    expect(t.refresh, 'R');
    expect(tokensFromBody(<String, dynamic>{'user': 1}), isNull);
    expect(tokensFromBody('x'), isNull);
  });
}
