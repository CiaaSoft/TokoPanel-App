import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/error/app_failure.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/captcha_widget.dart';
import '../../common/app_settings.dart';
import '../application/session_controller.dart';
import '../data/auth_repository.dart';
import 'auth_scaffold.dart';
import 'otp_screen.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;
  String? _captchaToken;
  int _captchaNonce = 0;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    final captchaOn =
        ref.read(publicSettingsProvider).valueOrNull?.captchaRequired ?? false;
    if (captchaOn && (_captchaToken == null || _captchaToken!.isEmpty)) {
      setState(() => _error = 'Selesaikan verifikasi CAPTCHA dulu.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await ref.read(sessionProvider.notifier).login(
            email: _email.text,
            password: _password.text,
            captcha: captchaOn ? _captchaToken : null,
          );
      if (!mounted) return;
      switch (result) {
        case LoginSuccess():
          break; // router mengarahkan ke beranda
        case LoginNeedsTwoFactor(:final email):
          context.push(
            '/login-2fa',
            extra: OtpArgs(email: email, mode: OtpMode.twoFactor),
          );
        case LoginNeedsEmailVerification(:final email):
          context.push(
            '/verify-otp',
            extra: OtpArgs(email: email, mode: OtpMode.verifyEmail),
          );
      }
    } on AppFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          // Token Turnstile sekali pakai: minta yang baru setelah dipakai.
          _captchaToken = null;
          _captchaNonce++;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final settings = ref.watch(publicSettingsProvider).valueOrNull;
    final captcha = settings?.captchaRequired ?? false;
    final captchaKey = settings?.captchaSiteKey ?? '';
    final notice = session is SessionLoggedOut ? session.notice : null;

    return AuthScaffold(
      title: 'Masuk',
      subtitle: 'Kelola server panel, saldo, dan pesananmu dari satu aplikasi.',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (notice != null && _error == null) FormErrorBanner(notice),
            if (_error != null) FormErrorBanner(_error!),
            if (captcha)
              CaptchaSection(
                key: ValueKey<int>(_captchaNonce),
                siteKey: captchaKey,
                onToken: (t) => _captchaToken = t,
              ),
            AppTextField(
              controller: _email,
              label: 'Email',
              icon: Icons.mail_outline_rounded,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const <String>[AutofillHints.email],
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.deny(RegExp(r'\s')),
              ],
              validator: Validators.email,
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _password,
              label: 'Kata sandi',
              icon: Icons.lock_outline_rounded,
              obscureText: _obscure,
              textInputAction: TextInputAction.done,
              autofillHints: const <String>[AutofillHints.password],
              onSubmitted: (_) => _submit(),
              validator: (v) => Validators.required(v, 'Kata sandi'),
              suffix: IconButton(
                icon: Icon(
                  _obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => context.push('/forgot'),
                child: const Text('Lupa kata sandi?'),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Masuk'),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Text(
                  'Belum punya akun?',
                  style: TextStyle(color: AppPalette.of(context).textSecondary),
                ),
                TextButton(
                  onPressed: () => context.push('/register'),
                  child: const Text('Daftar'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
