import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../components/molecules/rupi_loading_view.dart';
import '../components/providers/index.dart';
import '../components/templates/index.dart';
import '../lib/product_analytics.dart';
import 'app_shell.dart';
import 'auth_page.dart';
import 'onboarding_page.dart';

/// Root SaaS auth & closed-beta access gate deciding whether to render:
/// 1. Interactive Rupi loading splash while restoring Firebase session
/// 2. Full-screen [AuthPage] when Firebase is active & user is unauthenticated
/// 3. Closed-beta gate ([BetaAccessGateTemplate]) when signed in on Firebase
///    but not yet approved, suspended, revoked, or bound to another device
/// 4. First-time [OnboardingPage] for newly registered approved accounts
/// 5. UID-scoped [AppShell] for approved signed-in users or explicit guest mode
class AppEntryGate extends StatefulWidget {
  const AppEntryGate({super.key});

  @override
  State<AppEntryGate> createState() => _AppEntryGateState();
}

class _AppEntryGateState extends State<AppEntryGate> {
  String? _lastSyncedUid;
  bool _lastFirebaseReady = false;
  bool _sessionLoggedForUid = false;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final beta = context.watch<BetaAccessProvider?>();

    if (auth.isInitializing) {
      return const Scaffold(
        body: RupiLoadingView(message: 'Menyiapkan akun...'),
      );
    }

    if (auth.shouldShowAuthGate) {
      _lastSyncedUid = null;
      _sessionLoggedForUid = false;
      if (beta != null && beta.status != BetaAccessStatus.notRequired) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && auth.user == null) {
            unawaited(
              beta.syncForUser(null, isFirebaseReady: auth.isFirebaseReady),
            );
          }
        });
      }
      return const AuthPage();
    }

    final signedUser = auth.user;
    if (beta != null && auth.isFirebaseReady && signedUser != null) {
      if (_lastSyncedUid != signedUser.uid ||
          _lastFirebaseReady != auth.isFirebaseReady) {
        _lastSyncedUid = signedUser.uid;
        _lastFirebaseReady = auth.isFirebaseReady;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          unawaited(
            beta.syncForUser(signedUser, isFirebaseReady: auth.isFirebaseReady),
          );
        });
        return const Scaffold(
          body: RupiLoadingView(message: 'Memeriksa akses beta...'),
        );
      }

      if (beta.status == BetaAccessStatus.checking) {
        return const Scaffold(
          body: RupiLoadingView(message: 'Memeriksa akses beta...'),
        );
      }

      if (!beta.isAllowed) {
        return BetaAccessGateTemplate(
          status: beta.status,
          email: signedUser.email,
          isBusy: beta.isBusy,
          errorMessage: beta.errorMessage,
          onRedeemCode: (code, consent) async {
            await beta.redeemInviteCode(
              signedUser,
              code,
              researchConsent: consent,
            );
          },
          onTransferDevice: () async {
            await beta.transferActiveDevice(signedUser);
          },
          onRetryCheck: () async {
            await beta.syncForUser(
              signedUser,
              isFirebaseReady: auth.isFirebaseReady,
              force: true,
            );
          },
          onSignOut: () async {
            await auth.signOut();
            await beta.syncForUser(null, isFirebaseReady: auth.isFirebaseReady);
          },
        );
      }
    }

    if (auth.needsOnboarding) {
      return const OnboardingPage();
    }

    if (!_sessionLoggedForUid && signedUser != null) {
      _sessionLoggedForUid = true;
      ProductAnalytics.instance.log(ProductEvent.sessionStarted());
    }

    // Scope AppShell by active UID so switching accounts cleanly resets tab
    // state and re-initializes FinanceProvider for the new user.
    return AppShell(key: ValueKey<String>(auth.user?.uid ?? 'guest_demo'));
  }
}
