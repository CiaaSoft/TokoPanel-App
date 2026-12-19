import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/app_failure.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/common.dart';
import '../application/session_controller.dart';
import '../data/auth_repository.dart';
import 'auth_scaffold.dart';

enum OtpMode { verifyEmail, twoFactor }

class OtpArgs {
  const OtpArgs({required this.email, required this.mode});

  final String email;
  final OtpMode mode;
}

class OtpScreen extends ConsumerStatefulWidget {
  const OtpScreen({super.key, required this.args});

  final OtpArgs args;

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;
  int _cooldown = 45;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startCooldown(_cooldown);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _startCooldown(int seconds) {
    _timer?.cancel();
    setState(() => _cooldown = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      if (_cooldown <= 1) {
        t.cancel();
        setState(() => _cooldown = 0);
      } else {
        setState(() => _cooldown--);
      }
    });
  }

  Future<void> _submit() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final session = ref.read(sessionProvider.notifier);
      if (widget.args.mode == OtpMode.verifyEmail) {
        await session.verifyEmailOtp(
          email: widget.args.email,
          code: _code.text,
        );
      } else {
        await session.verifyTwoFactor(
          email: widget.args.email,
          code: _code.text,
        );
      }
      // Sukses: router otomatis pindah ke beranda.
    } on AppFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    try {
      final wait =
          await ref.read(authRepositoryProvider).resendOtp(widget.args.email);
      if (!mounted) return;
      _startCooldown(wait);
      showSnack(context, 'Kode baru dikirim ke ${widget.args.email}');
    } on AppFailure catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final twoFactor = widget.args.mode == OtpMode.twoFactor;
    return AuthScaffold(
      title: twoFactor ? 'Verifikasi 2 langkah' : 'Verifikasi email',
      subtitle: 'Masukkan kode yang dikirim ke ${widget.args.email}.',
      showBack: true,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (_error != null) FormErrorBanner(_error!),
            AppTextField(
              controller: _code,
              label: 'Kode verifikasi',
              icon: Icons.pin_outlined,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              maxLength: 8,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.digitsOnly,
              ],
              onSubmitted: (_) => _submit(),
              validator: Validators.code,
            ),
            const SizedBox(height: 20),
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
                  : const Text('Verifikasi'),
            ),
            if (!twoFactor) ...<Widget>[
              const SizedBox(height: 12),
              TextButton(
                onPressed: _cooldown > 0 ? null : _resend,
                child: Text(
                  _cooldown > 0
                      ? 'Kirim ulang kode ($_cooldown dtk)'
                      : 'Kirim ulang kode',
                ),
              ),
            ] else ...<Widget>[
              const SizedBox(height: 12),
              const Text(
                'Kode tidak sampai? Kembali lalu masuk lagi untuk meminta kode baru.',
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
