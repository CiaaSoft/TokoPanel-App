import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/error/app_failure.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/captcha_widget.dart';
import '../../common/app_settings.dart';
import '../application/session_controller.dart';
import '../data/auth_repository.dart';
import 'auth_scaffold.dart';
import 'otp_screen.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _referral = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;
  String? _captchaToken;
  int _captchaNonce = 0;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    _referral.dispose();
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
      final result = await ref.read(sessionProvider.notifier).register(
            name: _name.text,
            email: _email.text,
            password: _password.text,
            referral: _referral.text,
            captcha: captchaOn ? _captchaToken : null,
          );
      if (!mounted) return;
      switch (result) {
        case RegisterSuccess():
          break;
        case RegisterNeedsVerification(:final email):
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
    final settings = ref.watch(publicSettingsProvider).valueOrNull;
    final captcha = settings?.captchaRequired ?? false;
    final captchaKey = settings?.captchaSiteKey ?? '';
    return AuthScaffold(
      title: 'Buat akun',
      subtitle:
          'Daftar gratis, lalu verifikasi email untuk mulai memakai CiaaTopUp.',
      showBack: true,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (_error != null) FormErrorBanner(_error!),
            if (captcha)
              CaptchaSection(
                key: ValueKey<int>(_captchaNonce),
                siteKey: captchaKey,
                onToken: (t) => _captchaToken = t,
              ),
            AppTextField(
              controller: _name,
              label: 'Nama lengkap',
              icon: Icons.person_outline_rounded,
              textInputAction: TextInputAction.next,
              maxLength: 60,
              validator: (v) {
                final s = v?.trim() ?? '';
                if (s.length < 2) return 'Nama minimal 2 karakter';
                return null;
              },
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _email,
              label: 'Email',
              icon: Icons.mail_outline_rounded,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.deny(RegExp(r'\s')),
              ],
              validator: Validators.email,
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _password,
              label: 'Kata sandi (min. 8 karakter)',
              icon: Icons.lock_outline_rounded,
              obscureText: _obscure,
              textInputAction: TextInputAction.next,
              validator: Validators.newPassword,
              suffix: IconButton(
                icon: Icon(
                  _obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _confirm,
              label: 'Ulangi kata sandi',
              icon: Icons.lock_reset_rounded,
              obscureText: _obscure,
              textInputAction: TextInputAction.next,
              validator: (v) =>
                  v == _password.text ? null : 'Kata sandi tidak sama',
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _referral,
              label: 'Kode referral (opsional)',
              icon: Icons.card_giftcard_rounded,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
            ),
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
                  : const Text('Daftar'),
            ),
          ],
        ),
      ),
    );
  }
}
