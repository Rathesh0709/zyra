import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'core/providers/auth_provider.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/login_screen.dart';
import 'features/home/home_screen.dart';
import 'features/advanced_navigation/advanced_navigation_screen.dart';
import 'features/active_navigation/active_navigation_tab.dart';

void main() {
  runApp(
    const ProviderScope(
      child: NavigationApp(),
    ),
  );
}

final routerProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authStateProvider);

  return GoRouter(
    initialLocation: '/login',
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/home',
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: '/active-navigation',
        builder: (context, state) => const ActiveNavigationScreen(),
      ),
      GoRoute(
        path: '/advanced-navigation',
        builder: (context, state) => const AdvancedNavigationScreen(),
      ),
    ],
    redirect: (context, state) {
      final isLoggingIn = state.matchedLocation == '/login';

      // If not logged in and not on login page, redirect to login
      if (authState == null && !isLoggingIn) {
        return '/login';
      }

      // If logged in and on login page, redirect to home
      if (authState != null && isLoggingIn) {
        return '/home';
      }

      return null;
    },
  );
});

class NavigationApp extends ConsumerWidget {
  const NavigationApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'Navigation Assistant',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      routerConfig: router,
    );
  }
}
