import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/async_view.dart';
import '../../../shared/widgets/common.dart';
import '../application/session_controller.dart';

class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(sessionProvider);
    final p = AppPalette.of(context);

    if (state is SessionUnavailable) {
      return Scaffold(
        body: SafeArea(
          child: ErrorView(
            error: state.failure,
            onRetry: () => ref.read(sessionProvider.notifier).bootstrap(),
          ),
        ),
      );
    }

    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const BrandLogo(size: 96),
            const SizedBox(height: 20),
            Text(
              'CiaaTopUp',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text('Toko Panel', style: TextStyle(color: p.textSecondary)),
            const SizedBox(height: 32),
            const SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
          ],
        ),
      ),
    );
  }
}
