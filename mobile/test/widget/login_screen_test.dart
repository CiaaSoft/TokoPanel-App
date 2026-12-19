import 'package:ciaatopup/core/providers.dart';
import 'package:ciaatopup/core/storage/key_value_store.dart';
import 'package:ciaatopup/core/theme/app_theme.dart';
import 'package:ciaatopup/features/auth/presentation/login_screen.dart';
import 'package:ciaatopup/features/common/app_settings.dart';
import 'package:ciaatopup/shared/widgets/captcha_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app({bool captcha = false}) => ProviderScope(
      overrides: <Override>[
        keyValueStoreProvider.overrideWithValue(MemoryKeyValueStore()),
        publicSettingsProvider.overrideWith(
          (ref) async => AppSettings(
            captchaEnabled: captcha,
            captchaSiteKey: captcha ? 'site-key-uji-123' : '',
          ),
        ),
        // WebView tidak tersedia di tes: ganti dengan tombol tiruan.
        captchaBuilderProvider.overrideWithValue(
          (siteKey, onToken) => TextButton(
            onPressed: () => onToken('token-uji'),
            child: Text('captcha-tiruan:$siteKey'),
          ),
        ),
      ],
      child: MaterialApp(
        theme: buildTheme(Brightness.dark),
        home: const LoginScreen(),
      ),
    );

void main() {
  testWidgets('menampilkan validasi saat form kosong', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pump();
    expect(find.text('Email wajib diisi'), findsOneWidget);
    expect(find.text('Kata sandi wajib diisi'), findsOneWidget);
    // bootstrap sesi memakai timer splash; habiskan agar tes bersih
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('menolak format email salah', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pump();
    await tester.enterText(find.byType(TextFormField).first, 'bukan-email');
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pump();
    expect(find.text('Format email tidak valid'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('CAPTCHA tampil bila aktif dan wajib diselesaikan',
      (tester) async {
    await tester.pumpWidget(_app(captcha: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('captcha-tiruan:site-key-uji-123'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'a@b.co');
    await tester.enterText(find.byType(TextFormField).last, 'rahasia123');
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pump();
    expect(find.text('Selesaikan verifikasi CAPTCHA dulu.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('CAPTCHA tidak tampil bila nonaktif', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.textContaining('captcha-tiruan'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
  });
}
