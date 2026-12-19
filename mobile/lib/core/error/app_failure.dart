/// Semua kegagalan yang boleh sampai ke UI. Pesan sudah berbahasa Indonesia.
sealed class AppFailure implements Exception {
  const AppFailure(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

final class NetworkFailure extends AppFailure {
  const NetworkFailure([
    String message =
        'Tidak ada koneksi internet. Periksa jaringanmu lalu coba lagi.',
  ]) : super(message);
}

final class UnauthorizedFailure extends AppFailure {
  const UnauthorizedFailure([
    String message = 'Sesi berakhir. Silakan masuk lagi.',
  ]) : super(message, statusCode: 401);
}

final class ForbiddenFailure extends AppFailure {
  const ForbiddenFailure([String message = 'Akses ditolak.'])
      : super(message, statusCode: 403);
}

final class NotFoundFailure extends AppFailure {
  const NotFoundFailure([String message = 'Data tidak ditemukan.'])
      : super(message, statusCode: 404);
}

final class ValidationFailure extends AppFailure {
  const ValidationFailure(String message, {int? statusCode})
      : super(message, statusCode: statusCode ?? 400);
}

final class RateLimitFailure extends AppFailure {
  const RateLimitFailure([
    String message = 'Terlalu banyak percobaan. Coba lagi beberapa saat lagi.',
  ]) : super(message, statusCode: 429);
}

final class ServerFailure extends AppFailure {
  const ServerFailure([
    String message = 'Server sedang sibuk. Coba lagi sebentar lagi.',
    int? statusCode,
  ]) : super(message, statusCode: statusCode);
}

final class ParseFailure extends AppFailure {
  const ParseFailure([
    String message = 'Respons server tidak dikenali. Coba lagi nanti.',
  ]) : super(message);
}

final class UnknownFailure extends AppFailure {
  const UnknownFailure([String message = 'Terjadi kesalahan tak terduga.'])
      : super(message);
}

/// Mengambil pesan dari body error FastAPI:
/// `{"detail": "teks"}` atau `{"detail": [{"msg": "..."}]}`.
String? extractDetail(dynamic data) {
  if (data is! Map) return null;
  final d = data['detail'];
  if (d is String) return d.trim().isEmpty ? null : d.trim();
  if (d is List) {
    final msgs = d
        .map((e) => e is Map ? e['msg']?.toString() : e?.toString())
        .whereType<String>()
        .where((s) => s.isNotEmpty)
        .toList();
    return msgs.isEmpty ? null : msgs.join('. ');
  }
  if (d is Map && d['msg'] != null) return d['msg'].toString();
  return null;
}

AppFailure failureFromResponse(int? status, dynamic data) {
  final msg = extractDetail(data);
  switch (status) {
    case 401:
      return UnauthorizedFailure(msg ?? 'Sesi berakhir. Silakan masuk lagi.');
    case 403:
      return ForbiddenFailure(msg ?? 'Akses ditolak.');
    case 404:
      return NotFoundFailure(msg ?? 'Data tidak ditemukan.');
    case 429:
      return RateLimitFailure(
        msg ?? 'Terlalu banyak percobaan. Coba lagi beberapa saat lagi.',
      );
    case 400:
    case 409:
    case 422:
      return ValidationFailure(
        msg ?? 'Permintaan tidak valid.',
        statusCode: status,
      );
  }
  if (status != null && status >= 500) {
    return ServerFailure(
      msg ?? 'Server sedang sibuk. Coba lagi sebentar lagi.',
      status,
    );
  }
  return UnknownFailure(msg ?? 'Terjadi kesalahan tak terduga.');
}
