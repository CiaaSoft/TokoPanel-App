import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/config/app_config.dart';

/// Membangun tampilan CAPTCHA. Dipisah lewat provider supaya tes widget bisa
/// mengganti WebView (yang tidak tersedia di tes) dengan tiruan sederhana.
typedef CaptchaBuilder = Widget Function(
  String siteKey,
  ValueChanged<String?> onToken,
);

final captchaBuilderProvider = Provider<CaptchaBuilder>(
  (ref) =>
      (siteKey, onToken) => TurnstileView(siteKey: siteKey, onToken: onToken),
);

/// Bagian CAPTCHA di layar auth. Token dikirim lewat [onToken]:
/// string = lolos, null = belum selesai / kedaluwarsa / gagal.
class CaptchaSection extends ConsumerWidget {
  const CaptchaSection({
    super.key,
    required this.siteKey,
    required this.onToken,
  });

  final String siteKey;
  final ValueChanged<String?> onToken;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: ref.watch(captchaBuilderProvider)(siteKey, onToken),
    );
  }
}

/// Widget Cloudflare Turnstile di dalam WebView kecil.
///
/// HTML dimuat dengan `baseUrl` = domain website, sehingga hostname yang dilihat
/// Cloudflare sama dengan situs web (domain itu sudah terdaftar di widget
/// Turnstile). WebView hanya dipakai untuk kotak ini, bukan untuk aplikasi.
class TurnstileView extends StatefulWidget {
  const TurnstileView({
    super.key,
    required this.siteKey,
    required this.onToken,
  });

  final String siteKey;
  final ValueChanged<String?> onToken;

  @override
  State<TurnstileView> createState() => _TurnstileViewState();
}

class _TurnstileViewState extends State<TurnstileView> {
  static const Duration _readyTimeout = Duration(seconds: 20);

  late final WebViewController _controller;
  Timer? _timeout;
  bool _ready = false;
  bool _keyOk = true;
  String? _error;

  /// Site key Turnstile hanya berisi huruf, angka, `_`, dan `-`.
  static final RegExp _validKey = RegExp(r'^[A-Za-z0-9_-]{8,100}$');

  @override
  void initState() {
    super.initState();
    if (!_validKey.hasMatch(widget.siteKey)) {
      _keyOk = false;
      _error = 'Konfigurasi CAPTCHA dari server tidak valid.';
      return;
    }
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.transparent)
      ..addJavaScriptChannel('CiaaCaptcha', onMessageReceived: _onMessage)
      ..setNavigationDelegate(
        NavigationDelegate(onNavigationRequest: _onNavigation),
      );
    _load();
  }

  @override
  void dispose() {
    _timeout?.cancel();
    super.dispose();
  }

  void _load() {
    _ready = false;
    _timeout?.cancel();
    _timeout = Timer(_readyTimeout, () {
      if (mounted && !_ready) _fail('CAPTCHA tidak bisa dimuat.');
    });
    _controller.loadHtmlString(
      _html(widget.siteKey),
      baseUrl: AppConfig.apiBaseUrl,
    );
  }

  void _fail(String message) {
    widget.onToken(null);
    setState(() => _error = message);
  }

  void _retry() {
    setState(() => _error = null);
    _load();
  }

  void _onMessage(JavaScriptMessage m) {
    if (!mounted) return;
    final msg = m.message;
    if (msg == 'ready') {
      _ready = true;
      _timeout?.cancel();
    } else if (msg.startsWith('ok:')) {
      widget.onToken(msg.substring(3));
    } else if (msg == 'expired') {
      widget.onToken(null);
    } else if (msg.startsWith('err:')) {
      _fail('Verifikasi CAPTCHA gagal dimuat.');
    }
  }

  /// Hanya domain Cloudflare dan halaman HTML sendiri yang boleh dimuat.
  /// Tautan lain di dalam kotak CAPTCHA diblokir.
  FutureOr<NavigationDecision> _onNavigation(NavigationRequest request) {
    if (!request.isMainFrame) return NavigationDecision.navigate;
    final uri = Uri.tryParse(request.url);
    if (uri == null) return NavigationDecision.prevent;
    final base = Uri.tryParse(AppConfig.apiBaseUrl);
    final host = uri.host;
    final sameOrigin = base != null &&
        host == base.host &&
        (uri.path.isEmpty || uri.path == '/');
    final allowed = uri.scheme == 'about' ||
        uri.scheme == 'data' ||
        host == 'cloudflare.com' ||
        host.endsWith('.cloudflare.com') ||
        sameOrigin;
    return allowed ? NavigationDecision.navigate : NavigationDecision.prevent;
  }

  static String _html(String siteKey) => _template.replaceFirst(
        '__SITEKEY__',
        siteKey,
      );

  static const String _template = r'''
<!doctype html>
<html>
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<style>
  html,body{margin:0;padding:0;background:transparent;}
  body{display:flex;justify-content:center;align-items:center;min-height:72px;}
</style>
<script>
  function post(m){ try { CiaaCaptcha.postMessage(m); } catch (e) {} }
  function onTs(){
    try {
      turnstile.render('#w', {
        sitekey: '__SITEKEY__',
        theme: 'auto',
        callback: function(t){ post('ok:' + t); },
        'expired-callback': function(){ post('expired'); },
        'timeout-callback': function(){ post('expired'); },
        'error-callback': function(c){ post('err:' + c); }
      });
      post('ready');
    } catch (e) { post('err:render'); }
  }
</script>
<script src="https://challenges.cloudflare.com/turnstile/v0/api.js?onload=onTs&render=explicit" async defer onerror="post('err:load')"></script>
</head>
<body><div id="w"></div></body>
</html>
''';

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Row(
        children: <Widget>[
          Expanded(
            child: Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
          if (_keyOk)
            TextButton(onPressed: _retry, child: const Text('Muat ulang')),
        ],
      );
    }
    return SizedBox(
      height: 72,
      child: WebViewWidget(controller: _controller),
    );
  }
}
