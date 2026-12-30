import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_platform.dart';

import '../components/atoms/index.dart';
import '../components/providers/index.dart';
import '../components/templates/index.dart';

class AuthPage extends StatelessWidget {
  const AuthPage({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final finance = context.read<FinanceProvider>();

    return AuthTemplate(
      isLoading: auth.isLoading,
      isFirebaseReady: auth.isFirebaseReady,
      errorMessage: auth.errorMessage,
      infoMessage: auth.infoMessage,
      // Jendela masuk Google belum dicoba di aplikasi web iPhone, jadi di web
      // cukup dengan email dulu.
      onGoogleSignIn: AppPlatform.isWeb
          ? null
          : () async {
              final ok = await auth.signInWithGoogle();
              if (ok) {
                await finance.initialize();
              }
            },
      onAppleSignIn: AppPlatform.isWeb
          ? null
          : () async {
              final ok = await auth.signInWithApple();
              if (ok) {
                await finance.initialize();
              }
            },
      onEmailSignIn: (email, password) async {
        final ok = await auth.signInWithEmail(
          email: email,
          password: password,
        );
        if (ok) {
          await finance.initialize();
        }
      },
      onEmailSignUp: (fullName, email, password, confirmPassword) async {
        final ok = await auth.signUpWithEmail(
          fullName: fullName,
          email: email,
          password: password,
          confirmPassword: confirmPassword,
        );
        if (ok) {
          await finance.initialize();
        }
      },
      onSendPasswordReset: (email) async {
        final sent = await auth.sendPasswordResetEmail(email);
        if (!sent && context.mounted) {
          SakuToast.warning(
            context,
            title: 'Tautan belum terkirim',
            subtitle: auth.errorMessage ?? 'Coba lagi sebentar lagi.',
          );
        }
        return sent;
      },
      // Safari bisa membuang isi browser yang lama tidak dibuka, jadi di web
      // catatannya harus tersimpan di akun.
      onContinueAsGuest: AppPlatform.isWeb
          ? null
          : () {
              auth.continueAsGuest();
              finance.initialize();
            },
      onClearMessages: auth.clearMessages,
    );
  }
}
