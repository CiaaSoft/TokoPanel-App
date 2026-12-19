import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/account/presentation/account_screen.dart';
import '../../features/auth/application/session_controller.dart';
import '../../features/auth/presentation/forgot_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/otp_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/common/pending_feature_screen.dart';
import '../../features/history/presentation/history_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/home/presentation/shell_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/servers/presentation/server_detail_screen.dart';
import '../../features/servers/presentation/servers_screen.dart';
import '../../features/store/presentation/plan_detail_screen.dart';
import '../../features/store/presentation/store_screen.dart';

const _publicRoutes = <String>{
  '/login',
  '/register',
  '/verify-otp',
  '/login-2fa',
  '/forgot',
};

/// Menentukan tujuan berdasarkan status sesi. Dipisah agar mudah diuji.
String? redirectFor(SessionState session, String location) {
  if (session is SessionUnknown || session is SessionUnavailable) {
    return location == '/splash' ? null : '/splash';
  }
  if (session is SessionLoggedOut) {
    if (_publicRoutes.contains(location)) return null;
    return '/login';
  }
  // SessionActive
  if (location == '/splash' || _publicRoutes.contains(location)) {
    return '/home';
  }
  return null;
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen<SessionState>(sessionProvider, (_, __) => refresh.value++);
  ref.onDispose(refresh.dispose);

  OtpArgs? otpArgs(GoRouterState s) {
    final e = s.extra;
    return e is OtpArgs ? e : null;
  }

  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) =>
        redirectFor(ref.read(sessionProvider), state.matchedLocation),
    routes: <RouteBase>[
      GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
      GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, __) => const RegisterScreen()),
      GoRoute(path: '/forgot', builder: (_, __) => const ForgotScreen()),
      GoRoute(
        path: '/verify-otp',
        builder: (_, s) {
          final a = otpArgs(s);
          return a == null ? const LoginScreen() : OtpScreen(args: a);
        },
      ),
      GoRoute(
        path: '/login-2fa',
        builder: (_, s) {
          final a = otpArgs(s);
          return a == null ? const LoginScreen() : OtpScreen(args: a);
        },
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => ShellScreen(navigationShell: shell),
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/store',
                builder: (_, __) => const StoreScreen(),
                routes: <RouteBase>[
                  GoRoute(
                    path: 'plan/:id',
                    builder: (_, s) =>
                        PlanDetailScreen(planId: s.pathParameters['id'] ?? ''),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/servers',
                builder: (_, __) => const ServersScreen(),
                routes: <RouteBase>[
                  GoRoute(
                    path: ':id',
                    builder: (_, s) => ServerDetailScreen(
                      orderId: s.pathParameters['id'] ?? '',
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/history',
                builder: (_, __) => const HistoryScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/account',
                builder: (_, __) => const AccountScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/notifications',
        builder: (_, __) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/soon/:feature',
        builder: (_, s) =>
            PendingFeatureScreen(title: s.pathParameters['feature'] ?? 'Fitur'),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
