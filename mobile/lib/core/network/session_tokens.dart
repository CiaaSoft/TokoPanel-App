/// Pasangan token sesi. Backend saat ini mengirim token lewat cookie
/// `Set-Cookie`; backend baru (opt-in `X-Client: mobile`) menaruhnya di body.
class SessionTokens {
  const SessionTokens({required this.access, this.refresh});

  final String access;
  final String? refresh;
}

/// Format body: `{"tokens": {"access_token": "...", "refresh_token": "..."}}`.
SessionTokens? tokensFromBody(dynamic body) {
  if (body is! Map) return null;
  final t = body['tokens'];
  if (t is! Map) return null;
  final access = t['access_token'];
  if (access is! String || access.isEmpty) return null;
  final refresh = t['refresh_token'];
  return SessionTokens(
    access: access,
    refresh: refresh is String && refresh.isNotEmpty ? refresh : null,
  );
}

String? _cookieValue(String joined, String name) {
  final re = RegExp('(?:^|[,\\s])$name=([^;,\\s]+)', multiLine: true);
  final m = re.firstMatch(joined);
  if (m == null) return null;
  final v = m.group(1);
  if (v == null || v.isEmpty || v == '""') return null;
  return v;
}

/// Membaca `access_token` / `refresh_token` dari header `Set-Cookie`.
SessionTokens? tokensFromSetCookie(List<String>? headers) {
  if (headers == null || headers.isEmpty) return null;
  final joined = headers.join('\n');
  final access = _cookieValue(joined, 'access_token');
  if (access == null) return null;
  return SessionTokens(
    access: access,
    refresh: _cookieValue(joined, 'refresh_token'),
  );
}
