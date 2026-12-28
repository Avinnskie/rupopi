import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuflow/src/components/atoms/pill_button.dart';
import 'package:sakuflow/src/components/atoms/rupi_rive_mascot.dart';
import 'package:sakuflow/src/components/molecules/rupi_loading_view.dart';
import 'package:sakuflow/src/components/templates/account_template.dart';
import 'package:sakuflow/src/components/templates/auth_template.dart';
import 'package:sakuflow/src/components/templates/onboarding_template.dart';
import 'package:sakuflow/src/data/user_profile_model.dart';
import 'package:sakuflow/src/lib/auth_validators.dart';
import 'package:sakuflow/src/lib/rupopi_avatar.dart';

void main() {
  group('AuthValidators & UserProfileModel SaaS guarantees', () {
    test('validates emails, password strength, and localized Firebase errors', () {
      expect(AuthValidators.validateEmail(''), isNotNull);
      expect(AuthValidators.validateEmail('bukan-email'), isNotNull);
      expect(AuthValidators.validateEmail('avin@rupopi.id'), isNull);

      expect(
        AuthValidators.validateSignUpPassword('123456'),
        isNotNull, // too short & no letters
      );
      expect(
        AuthValidators.validateSignUpPassword('abcdefgh'),
        isNotNull, // no digits
      );
      expect(AuthValidators.validateSignUpPassword('rupopi123'), isNull);

      expect(
        AuthValidators.evaluatePasswordStrength('abc').score,
        lessThanOrEqualTo(1),
      );
      expect(
        AuthValidators.evaluatePasswordStrength('Rupopi2026!').score,
        4,
      );

      expect(
        AuthValidators.validateConfirmPassword('rupopi123', 'beda1234'),
        isNotNull,
      );
      expect(
        AuthValidators.validateConfirmPassword('rupopi123', 'rupopi123'),
        isNull,
      );

      expect(
        AuthValidators.mapFirebaseAuthError('email-already-in-use'),
        contains('sudah terdaftar'),
      );
      expect(
        AuthValidators.mapFirebaseAuthError('requires-recent-login'),
        contains('keamanan'),
      );
    });

    test('UserProfileModel never self-escalates planTier on create or update', () {
      const profile = UserProfileModel(
        uid: 'u1',
        fullName: 'Avin',
        email: 'avin@rupopi.id',
        planTier: SubscriptionTier.pro,
        allowanceCycleDay: 25,
        usageGoals: ['daily_tracking', 'saving_goals'],
        customGoalNote: 'Untuk pisahkan dana proyek dan pribadi',
      );

      final createMap = profile.toFirestoreCreate();
      expect(createMap['planTier'], 'free');
      expect(createMap['allowanceCycleDay'], 25);
      expect(createMap['usageGoals'], ['daily_tracking', 'saving_goals']);
      expect(
        createMap['customGoalNote'],
        'Untuk pisahkan dana proyek dan pribadi',
      );

      final updateMap = profile.toFirestoreUpdate();
      expect(updateMap.containsKey('planTier'), isFalse);

      final fallbackUpdate = profile.toFirestoreUpdate(
        includeGoalFields: false,
      );
      expect(fallbackUpdate.containsKey('usageGoals'), isFalse);
      expect(fallbackUpdate.containsKey('customGoalNote'), isFalse);
      expect(fallbackUpdate['onboardingCompleted'], isFalse);
      expect(updateMap.containsKey('createdAt'), isFalse);
      expect(updateMap['usageGoals'], ['daily_tracking', 'saving_goals']);
      expect(
        updateMap['customGoalNote'],
        'Untuk pisahkan dana proyek dan pribadi',
      );
      final appleProfile = profile.copyWith(authProvider: 'apple');
      expect(appleProfile.toFirestoreCreate()['authProvider'], 'apple');
      expect(appleProfile.toFirestoreUpdate()['authProvider'], 'apple');
    });
  });

  group('SaaS Auth, Onboarding, and Account UI at 360x780', () {
    testWidgets('AuthTemplate validates inputs, switches to Sign-Up, and opens Forgot Password', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var guestTapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: AuthTemplate(
            isLoading: false,
            isFirebaseReady: true,
            onGoogleSignIn: () async {},
            onAppleSignIn: () async {},
            showAppleSignIn: true,
            onEmailSignIn: (_, _) async {},
            onEmailSignUp: (_, _, _, _) async {},
            onSendPasswordReset: (_) async => true,
            onContinueAsGuest: () => guestTapped = true,
            onClearMessages: () {},
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1600));

      // Unified Welcome Onboarding + Login Hero renders directly as entry screen
      expect(find.text('Uangmu.\nKendalimu.'), findsOneWidget);
      expect(find.text('Mulai Sekarang'), findsOneWidget);
      expect(find.text('Sudah punya akun? Masuk'), findsOneWidget);
      expect(find.text('Coba dulu tanpa akun'), findsOneWidget);

      // Default PillButton uses consistent Dark Ink primary hierarchy
      expect(
        const PillButton(label: 'Simpan', onPressed: null).variant,
        PillButtonVariant.darkSolid,
      );

      // Tap "Sudah punya akun? Masuk" -> transitions cleanly to Auth Form
      await tester.tap(find.text('Sudah punya akun? Masuk'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 420));

      expect(find.text('Masuk ke Rupopi'), findsOneWidget);
      expect(find.text('Lanjutkan dengan Apple'), findsOneWidget);
      expect(find.text('Lanjutkan dengan Google'), findsOneWidget);
      expect(find.byType(RupiInteractiveMascot), findsOneWidget);

      // Focus password field -> Rupi enters shy peek-a-boo mode
      await tester.tap(find.byType(TextField).at(1));
      await tester.pump();
      expect(
        tester.widget<RupiInteractiveMascot>(find.byType(RupiInteractiveMascot)).isShy,
        isTrue,
      );
      // Reveal password -> Rupi peeks playfully (wink)
      await tester.tap(find.byTooltip('Tampilkan sandi'));
      await tester.pump();
      final peekingMascot = tester.widget<RupiInteractiveMascot>(
        find.byType(RupiInteractiveMascot),
      );
      expect(peekingMascot.isShy, isFalse);
      expect(peekingMascot.mood, RupiMood.wink);

      // Submit empty form shows inline validation
      await tester.tap(find.text('Masuk dengan Email'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Email wajib diisi.'), findsOneWidget);

      // Open Forgot Password page
      await tester.tap(find.text('Lupa Kata Sandi?'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Reset Kata Sandi'), findsOneWidget);
      Navigator.of(tester.element(find.text('Reset Kata Sandi'))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));

      // Switch to Daftar Baru and verify PasswordStrengthMeter appears
      await tester.tap(find.text('Daftar Baru'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Nama Lengkap'), findsOneWidget);
      expect(find.text('Konfirmasi Kata Sandi'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(2), 'Rupopi2026!');
      await tester.pump();
      expect(find.text('Kekuatan: Sangat Kuat'), findsOneWidget);

      // System back on Auth Form returns smoothly to unified Welcome Hero
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 420));
      expect(find.text('Uangmu.\nKendalimu.'), findsOneWidget);

      // Guest mode callback works directly from Welcome Hero
      await tester.tap(find.text('Coba dulu tanpa akun'));
      expect(guestTapped, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('OnboardingTemplate and AccountTemplate render cleanly with zero overflow', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      List<String> capturedGoals = const [];
      String? capturedCustomNote;
      int capturedCycleDay = 0;
      double capturedInitialBalance = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: OnboardingTemplate(
            initialName: 'Avin',
            isLoading: false,
            onComplete: ({
              required fullName,
              required monthlyIncomeTarget,
              required allowanceCycleDay,
              required initialMainBalance,
              required usageGoals,
              customGoalNote,
            }) async {
              capturedGoals = usageGoals;
              capturedCustomNote = customGoalNote;
              capturedCycleDay = allowanceCycleDay;
              capturedInitialBalance = initialMainBalance;
            },
            onSkip: () async {},
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      // Post-signup onboarding opens straight onto Goal Discovery (no duplicate welcome)
      expect(find.text('Pakai Rupopi untuk apa?'), findsOneWidget);

      // Select 2 goals + expandable custom need note
      await tester.tap(find.text('Catat harian & struk'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Fokus menabung'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.ensureVisible(find.text('Kebutuhan lainnya'));
      await tester.tap(find.text('Kebutuhan lainnya'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.enterText(
        find.byType(TextField).first,
        'Bantu catat uang kas komunitas',
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Lanjut (3 dipilih)'), findsOneWidget);

      // Advance to Refined Final Setup Page with live card preview & quick presets
      await tester.tap(find.text('Lanjut (3 dipilih)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(find.text('Atur Ritme Keuanganmu'), findsOneWidget);
      expect(find.text('Halo, Avin!'), findsOneWidget);

      // Tap quick balance preset "Rp 1jt" -> updates live preview card immediately
      await tester.ensureVisible(find.text('Rp 1jt'));
      await tester.tap(find.text('Rp 1jt'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Rp 1.000.000'), findsOneWidget);

      // Open custom 1-31 payday picker via "Lainnya" and pick date 20
      await tester.ensureVisible(find.text('Lainnya'));
      await tester.tap(find.text('Lainnya'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Pilih Tanggal Rutin'), findsOneWidget);
      await tester.tap(find.text('20'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Siklus tiap tgl 20'), findsOneWidget);

      await tester.tap(find.text('Mulai Pakai Rupopi'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(capturedGoals, containsAll(['daily_tracking', 'saving_goals']));
      expect(capturedCustomNote, 'Bantu catat uang kas komunitas');
      expect(capturedCycleDay, 20);
      expect(capturedInitialBalance, 1000000);
      expect(tester.takeException(), isNull);

      var galleryPicked = false;
      (String, String?)? savedIdentity;
      await tester.pumpWidget(
        MaterialApp(
          home: AccountTemplate(
            isSignedInCloud: true,
            isLoading: false,
            displayName: 'Avin Pratama',
            emailLabel: 'avin@rupopi.id',
            isEmailVerified: false,
            hasPasswordProvider: true,
            hasGoogleProvider: false,
            planTier: SubscriptionTier.free,
            profile: const UserProfileModel(
              uid: 'u1',
              fullName: 'Avin Pratama',
              email: 'avin@rupopi.id',
              allowanceCycleDay: 25,
              monthlyIncomeTarget: 5000000,
            ),
            paydayDay: 25,
            onPickPhotoFromGallery: () async {
              galleryPicked = true;
              return null;
            },
            onPickPhotoFromCamera: () async => null,
            onSyncNow: () async {},
            onSaveIdentity: ({required name, avatarPath}) async {
              savedIdentity = (name, avatarPath);
              return true;
            },
            onSavePayday: (_) async => true,
            onSaveIncomeTarget: (_) async => true,
            onSendEmailVerification: () async => true,
            onCheckVerification: ({required isQuiet}) async {},
            onChangePassword: ({
              required currentPassword,
              required newPassword,
              required confirmPassword,
            }) async =>
                true,
            onLinkGoogle: () async {},
            onSignOut: () async {},
            onDeleteAccount: ({currentPassword}) async => true,
            onGoToSignIn: () {},
            onResetDemoData: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Profil'), findsOneWidget);
      expect(find.text('Rupopi Free'), findsOneWidget);
      expect(find.text('Email belum diverifikasi'), findsOneWidget);
      expect(find.text('Gajian tiap tanggal 25'), findsOneWidget);
      expect(find.text('Ubah Kata Sandi'), findsOneWidget);
      expect(find.text('Hubungkan Google'), findsOneWidget);
      expect(find.text('Hapus Akun'), findsOneWidget);
      // Verify no robotic/sync/machine jargon is shown on the refined Profile page
      expect(find.textContaining('Sinkron'), findsNothing);
      expect(find.textContaining('Cloud'), findsNothing);
      expect(find.textContaining('Firestore'), findsNothing);

      // Foto dan nama diubah di satu halaman, baru berlaku setelah disimpan.
      await tester.tap(find.byTooltip('Edit profil'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Galeri'));
      await tester.pumpAndSettle();
      expect(galleryPicked, isTrue);
      await tester.tap(find.bySemanticsLabel('Wisudawan'));
      await tester.pumpAndSettle();
      expect(savedIdentity, isNull);
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(savedIdentity?.$1, 'Avin Pratama');
      expect(RupopiAvatar.isCharacter(savedIdentity?.$2), isTrue);
      expect(find.text('Edit Profil'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'RupiLoadingView renders minimally at 360x780 and stays interactive with zero overflow',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1080, 2340);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: RupiLoadingView(
                message: 'Menyiapkan akun...',
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Rupopi'), findsOneWidget);
        expect(find.text('Menyiapkan akun...'), findsOneWidget);
        expect(find.text('Ketuk Rupi sambil menunggu'), findsNothing);

        // Quiet tap on Rupi still hops cleanly without cluttering UI
        await tester.tap(find.byType(RupiInteractiveMascot));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 280));

        expect(find.byType(RupiInteractiveMascot), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
