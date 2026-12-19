import 'dart:convert';
import 'dart:typed_data';

import 'package:ciaatopup/core/error/app_failure.dart';
import 'package:ciaatopup/core/network/api_client.dart';
import 'package:ciaatopup/core/network/session_tokens.dart';
import 'package:ciaatopup/core/storage/key_value_store.dart';
import 'package:ciaatopup/core/storage/token_store.dart';
import 'package:ciaatopup/features/auth/data/auth_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);

  final ResponseBody Function(RequestOptions options, int callNumber) handler;
  final List<RequestOptions> requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return handler(options, requests.length);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(
  Object body,
  int status, {
  Map<String, List<String>>? headers,
}) =>
    ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>['application/json'],
        ...?headers,
      },
    );

({ApiClient client, TokenStore tokens, _FakeAdapter adapter}) _setup(
  ResponseBody Function(RequestOptions, int) handler,
) {
  final kv = MemoryKeyValueStore();
  final tokens = TokenStore(kv);
  final adapter = _FakeAdapter(handler);
  final dio = Dio(BaseOptions(baseUrl: 'https://example.test/api'))
    ..httpClientAdapter = adapter;
  final client = ApiClient(tokens: tokens, device: DeviceIdStore(kv), dio: dio);
  return (client: client, tokens: tokens, adapter: adapter);
}

void main() {
  test('menambahkan header device, client, dan Authorization', () async {
    final s = _setup((o, n) => _json(<String, dynamic>{'ok': true}, 200));
    await s.tokens.save(const SessionTokens(access: 'tok123'));
    await s.client.getMap('/auth/me');
    final h = s.adapter.requests.single.headers;
    expect(h['Authorization'], 'Bearer tok123');
    expect(h['X-Client'], 'mobile');
    expect((h['X-Device-Id'] as String).length >= 8, isTrue);
  });

  test('endpoint publik tidak mengirim Authorization', () async {
    final s = _setup((o, n) => _json(<String, dynamic>{'ok': true}, 200));
    await s.tokens.save(const SessionTokens(access: 'tok123'));
    await s.client.getMap('/public/settings', auth: false);
    expect(s.adapter.requests.single.headers.containsKey('Authorization'),
        isFalse);
  });

  test('401 menjadi UnauthorizedFailure dan memicu event sesi', () async {
    final s = _setup(
      (o, n) => _json(<String, dynamic>{'detail': 'Token tidak valid'}, 401),
    );
    await s.tokens.save(const SessionTokens(access: 'old'));
    var fired = 0;
    final sub = s.client.onUnauthorized.listen((_) => fired++);
    await expectLater(
      s.client.getMap('/auth/me'),
      throwsA(isA<UnauthorizedFailure>()),
    );
    await Future<void>.delayed(Duration.zero);
    expect(fired, 1);
    await sub.cancel();
  });

  test('GET diulang pada 503 lalu berhasil', () async {
    final s = _setup((o, n) => n < 2
        ? _json(<String, dynamic>{'detail': 'sibuk'}, 503)
        : _json(<String, dynamic>{'items': <dynamic>[]}, 200));
    final r = await s.client.getMap('/plans', auth: false);
    expect(r['items'], <dynamic>[]);
    expect(s.adapter.requests.length, 2);
  });

  test('POST tidak pernah diulang otomatis', () async {
    final s = _setup(
      (o, n) => _json(<String, dynamic>{'detail': 'gagal'}, 503),
    );
    await expectLater(
      s.client.postMap('/checkout/balance',
          data: <String, dynamic>{'plan_id': 'x'}),
      throwsA(isA<ServerFailure>()),
    );
    expect(s.adapter.requests.length, 1);
  });

  test('422 detail array menjadi pesan validasi', () async {
    final s = _setup(
      (o, n) => _json(<String, dynamic>{
        'detail': <dynamic>[
          <String, dynamic>{'msg': 'Email tidak valid'},
        ],
      }, 422),
    );
    await expectLater(
      s.client.postMap('/auth/register', auth: false),
      throwsA(isA<ValidationFailure>()),
    );
  });

  test('login menyimpan token dari Set-Cookie', () async {
    final s = _setup(
      (o, n) => _json(
        <String, dynamic>{
          'user': <String, dynamic>{
            'id': 'u1',
            'name': 'Budi',
            'email': 'b@x.id'
          },
        },
        200,
        headers: <String, List<String>>{
          'set-cookie': <String>[
            'access_token=AAA.BBB.CCC; Path=/; HttpOnly',
            'refresh_token=RRR.SSS.TTT; Path=/; HttpOnly',
          ],
        },
      ),
    );
    final repo = AuthRepository(s.client, s.tokens);
    final result = await repo.login(email: ' B@X.id ', password: 'rahasia123');
    expect(result, isA<LoginSuccess>());
    expect(s.tokens.current!.access, 'AAA.BBB.CCC');
    expect(s.tokens.current!.refresh, 'RRR.SSS.TTT');
    final sent = jsonDecode(s.adapter.requests.single.data is String
        ? s.adapter.requests.single.data as String
        : jsonEncode(s.adapter.requests.single.data)) as Map<String, dynamic>;
    expect(sent['email'], 'b@x.id');
  });

  test('login 2FA tidak menyimpan token', () async {
    final s = _setup(
      (o, n) => _json(
        <String, dynamic>{'twofa_required': true, 'email': 'b@x.id'},
        200,
      ),
    );
    final repo = AuthRepository(s.client, s.tokens);
    final result = await repo.login(email: 'b@x.id', password: 'x');
    expect(result, isA<LoginNeedsTwoFactor>());
    expect(s.tokens.current, isNull);
  });

  test('logout selalu menghapus token lokal walau server gagal', () async {
    final s = _setup(
      (o, n) => _json(<String, dynamic>{'detail': 'error'}, 500),
    );
    await s.tokens.save(const SessionTokens(access: 'abc'));
    await AuthRepository(s.client, s.tokens).logout();
    expect(s.tokens.current, isNull);
  });
}
