import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';

import '../config/app_config.dart';
import '../error/app_failure.dart';
import '../storage/token_store.dart';
import '../utils/json.dart';

/// Klien HTTP tunggal ke backend Toko Panel.
///
/// - Menambahkan `X-Device-Id`, `X-Client: mobile`, dan `Authorization: Bearer`.
/// - Mengubah semua kegagalan menjadi [AppFailure] (UI tidak melihat Dio).
/// - Retry otomatis HANYA untuk permintaan yang diberi `retry: true` (GET).
///   Permintaan POST (pembayaran, order) tidak pernah diulang otomatis.
class ApiClient {
  ApiClient({
    required this.tokens,
    required this.device,
    Dio? dio,
    String? baseUrl,
  }) : dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: baseUrl ?? AppConfig.apiRoot,
                connectTimeout: const Duration(seconds: 10),
                receiveTimeout: const Duration(seconds: 30),
                sendTimeout: const Duration(seconds: 20),
                headers: const <String, dynamic>{'Accept': 'application/json'},
                validateStatus: (s) => s != null && s >= 200 && s < 300,
              ),
            ) {
    this.dio.interceptors.add(InterceptorsWrapper(onRequest: _onRequest));
  }

  final Dio dio;
  final TokenStore tokens;
  final DeviceIdStore device;

  final StreamController<void> _unauthorized =
      StreamController<void>.broadcast();

  /// Terpicu saat server menolak token yang sedang dipakai (401).
  Stream<void> get onUnauthorized => _unauthorized.stream;

  Future<void> _onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    options.headers['X-Device-Id'] = await device.get();
    options.headers['X-Client'] = 'mobile';
    if (options.extra['auth'] != false) {
      final t = tokens.current;
      if (t != null) options.headers['Authorization'] = 'Bearer ${t.access}';
    }
    handler.next(options);
  }

  Future<Response<dynamic>> request(
    String method,
    String path, {
    Object? data,
    Map<String, dynamic>? query,
    bool auth = true,
    Duration? receiveTimeout,
    bool retry = false,
  }) async {
    final maxAttempts = retry ? 3 : 1;
    AppFailure? last;
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        return await dio.request<dynamic>(
          path,
          data: data,
          queryParameters: query,
          options: Options(
            method: method,
            extra: <String, dynamic>{'auth': auth},
            receiveTimeout: receiveTimeout,
          ),
        );
      } on DioException catch (e) {
        final failure = _toFailure(e);
        if (failure is UnauthorizedFailure && auth && tokens.current != null) {
          _unauthorized.add(null);
        }
        last = failure;
        if (!retry || !_retryable(failure) || attempt == maxAttempts) {
          throw failure;
        }
        await Future<void>.delayed(
          Duration(milliseconds: 400 * attempt * attempt),
        );
      }
    }
    throw last ?? const UnknownFailure();
  }

  Future<Map<String, dynamic>> getMap(
    String path, {
    Map<String, dynamic>? query,
    bool auth = true,
  }) async =>
      _asMapOrThrow(
        await request('GET', path, query: query, auth: auth, retry: true),
      );

  Future<Map<String, dynamic>> postMap(
    String path, {
    Object? data,
    bool auth = true,
    Duration? receiveTimeout,
  }) async =>
      _asMapOrThrow(
        await request(
          'POST',
          path,
          data: data,
          auth: auth,
          receiveTimeout: receiveTimeout,
        ),
      );

  Map<String, dynamic> _asMapOrThrow(Response<dynamic> res) {
    final d = res.data;
    if (d is Map) return asMap(d);
    throw const ParseFailure();
  }

  bool _retryable(AppFailure f) {
    if (f is NetworkFailure) return true;
    if (f is ServerFailure) {
      return f.statusCode == null ||
          const {502, 503, 504, 520}.contains(f.statusCode);
    }
    return false;
  }

  AppFailure _toFailure(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
      case DioExceptionType.connectionError:
        return const NetworkFailure();
      case DioExceptionType.badCertificate:
        return const NetworkFailure(
          'Koneksi aman ke server gagal (sertifikat tidak valid).',
        );
      case DioExceptionType.badResponse:
        return failureFromResponse(e.response?.statusCode, e.response?.data);
      case DioExceptionType.cancel:
        return const UnknownFailure('Permintaan dibatalkan.');
      case DioExceptionType.unknown:
        final err = e.error;
        if (err is SocketException || err is HandshakeException) {
          return const NetworkFailure();
        }
        return const UnknownFailure();
    }
  }

  void dispose() {
    _unauthorized.close();
    dio.close();
  }
}
