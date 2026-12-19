import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/app_failure.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/captcha_widget.dart';
import '../../common/app_settings.dart';
import '../application/session_controller.dart';
import '../data/auth_repository.dart';
import 'auth_scaffold.dart';

class ForgotScreen extends ConsumerStatefulWidget {
  const ForgotScreen({super.key});

  @override
  ConsumerState<ForgotScreen> createState() => _ForgotScreenState();
}

class _ForgotScreenState extends ConsumerState<ForgotScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  bool _codeSent = false;
  bool _busy = false;
  String? _error;
  String? _captchaToken;
  int _captchaNonce = 0;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    final captchaOn = !_codeSent &&
        (ref.read(publicSettingsProvider).valueOrNull?.captchaRequired ??
            false);
    if (captchaOn && (_captchaToken == null || _captchaToken!.isEmpty)) {
      setState(() => _error = 'Selesaikan verifikasi CAPTCHA dulu.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!_codeSent) {
        await ref.read(authRepositoryProvider).forgotPassword(
              _email.text,
              captcha: captchaOn ? _captchaToken : null,
            );
        if (mounted) setState(() => _codeSent = true);
      } else {
        await ref.read(sessionProvider.notifier).resetPassword(
              email: _email.text,
              code: _code.text,
              password: _password.text,
            );
        // Sukses: sesi aktif, router pindah ke beranda.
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
    final settings = ref.watch(publicSettingsProvider).valueOrNull;
    final captcha = settings?.captchaRequired ?? false;
    final captchaKey = settings?.captchaSiteKey ?? '';
    return AuthScaffold(
      title: 'Lupa kata sandi',
      subtitle: _codeSent
          ? 'Masukkan kode dari email dan buat kata sandi baru.'
          : 'Kami kirim kode pemulihan ke email akunmu.',
      showBack: true,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (_error != null) FormErrorBanner(_error!),
            if (captcha && !_codeSent)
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
              enabled: !_codeSent,
              textInputAction: TextInputAction.next,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.deny(RegExp(r'\s')),
              ],
              validator: Validators.email,
            ),
            if (_codeSent) ...<Widget>[
              const SizedBox(height: 14),
              AppTextField(
                controller: _code,
                label: 'Kode dari email',
                icon: Icons.pin_outlined,
                keyboardType: TextInputType.number,
                maxLength: 8,
                textInputAction: TextInputAction.next,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                ],
                validator: Validators.code,
              ),
              const SizedBox(height: 14),
              AppTextField(
                controller: _password,
                label: 'Kata sandi baru (min. 8 karakter)',
                icon: Icons.lock_outline_rounded,
                obscureText: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                validator: Validators.newPassword,
              ),
            ],
            const SizedBox(height: 24),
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
                  : Text(_codeSent ? 'Atur ulang & masuk' : 'Kirim kode'),
            ),
          ],
        ),
      ),
    );
  }
}
