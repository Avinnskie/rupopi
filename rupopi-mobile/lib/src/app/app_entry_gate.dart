import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../components/molecules/rupi_loading_view.dart';
import '../components/providers/index.dart';
import 'app_shell.dart';
import 'auth_page.dart';
import 'onboarding_page.dart';

/// Root SaaS auth gate deciding whether to render:
/// 1. Interactive Rupi loading splash while restoring Firebase session
/// 2. Full-screen [AuthPage] when Firebase is active & user is unauthenticated
/// 3. First-time [OnboardingPage] for newly registered accounts
/// 4. UID-scoped [AppShell] for signed-in users or explicit guest demo mode
class AppEntryGate extends StatelessWidget {
  const AppEntryGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    if (auth.isInitializing) {
      return const Scaffold(
        body: RupiLoadingView(
          message: 'Menyiapkan akun...',
        ),
      );
    }

    if (auth.shouldShowAuthGate) {
      return const AuthPage();
    }

    if (auth.needsOnboarding) {
      return const OnboardingPage();
    }

    // Scope AppShell by active UID so switching accounts cleanly resets tab
    // state and re-initializes FinanceProvider for the new user.
    return AppShell(
      key: ValueKey<String>(auth.user?.uid ?? 'guest_demo'),
    );
  }
}
