import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/main.dart';
import 'package:sakuflow/src/components/atoms/index.dart';
import 'package:sakuflow/src/components/organisms/email_verification_card.dart';
import 'package:sakuflow/src/components/organisms/profile_pages.dart';
import 'package:sakuflow/src/components/providers/index.dart';
import 'package:sakuflow/src/data/wallet_model.dart';
import 'package:sakuflow/src/lib/device_data_guard.dart';
import 'package:sakuflow/src/lib/payday.dart';
import 'package:sakuflow/src/lib/rupopi_avatar.dart';
import 'package:shared_preferences/shared_preferences.dart';

void _usePhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('tanggal gajian', () {
    test('berulang tiap bulan dan menyesuaikan bulan pendek', () {
      final now = DateTime(2026, 12, 28, 10);
      expect(Payday.nextAfter(now, 25), DateTime(2027, 1, 25));
      expect(Payday.nextAfter(now, 31), DateTime(2026, 12, 31));
      expect(
        Payday.nextAfter(DateTime(2027, 2, 3), 31),
        DateTime(2027, 2, 28),
      );
      expect(Payday.daysUntil(now, 28), 0);
      expect(Payday.daysUntil(now, 29), 1);
      expect(Payday.daysUntil(now, 25), 28);
      expect(Payday.daysUntil(DateTime(2027, 2, 28), 31), 0);
    });

    test('lanjut ke bulan berikutnya setelah gajian lewat', () async {
      final now = DateTime.now();
      final lastMonth = DateTime(now.year, now.month - 1, 10);
      SharedPreferences.setMockInitialValues({
        'rupopi_next_allowance_date_v1': lastMonth.toIso8601String(),
        'rupopi_allowance_cycle_day_v1': 10,
      });
      final finance = FinanceProvider();
      await finance.initialize();
      expect(finance.nextAllowanceDate, Payday.nextAfter(now, 10));
    });

    test('mengikuti profil di HP baru, tanpa menimpa tanggal yang digeser', () async {
      final now = DateTime.now();
      final fresh = FinanceProvider();
      await fresh.initialize();
      await fresh.adoptAllowanceCycleDay(17);
      expect(fresh.nextAllowanceDate, Payday.nextAfter(now, 17));

      final moved = DateTime(now.year, now.month, now.day + 5);
      await fresh.setNextAllowanceDate(moved);
      await fresh.adoptAllowanceCycleDay(17);
      expect(fresh.nextAllowanceDate, moved);

      final reopened = FinanceProvider();
      await reopened.initialize();
      await reopened.adoptAllowanceCycleDay(17);
      expect(reopened.nextAllowanceDate, moved);
    });
  });

  group('mode tamu', () {
    test('nama, target, dan tanggal gajian tersimpan di HP', () async {
      final auth = AuthProvider();
      await Future<void>.delayed(Duration.zero);
      expect(auth.displayName, 'Tamu Rupopi');
      expect(auth.chosenName, isEmpty);
      expect(auth.allowanceCycleDay, isNull);

      expect(await auth.updateProfile(fullName: ' Sari '), isTrue);
      expect(auth.displayName, 'Sari');
      // Mengisi nama saja belum berarti tanggal gajiannya tanggal 1.
      expect(auth.allowanceCycleDay, isNull);
      await auth.updateProfile(allowanceCycleDay: 25);
      await auth.updateProfile(monthlyIncomeTarget: 3000000);

      final reopened = AuthProvider();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(reopened.displayName, 'Sari');
      expect(reopened.allowanceCycleDay, 25);
      expect(reopened.profile?.monthlyIncomeTarget, 3000000);
      expect(await reopened.updateProfile(fullName: 'S'), isFalse);
      expect(reopened.displayName, 'Sari');
    });

    test('ikut terhapus saat data mode tamu dihapus', () async {
      final auth = AuthProvider();
      await auth.updateProfile(fullName: 'Sari', allowanceCycleDay: 25);
      await auth.useCharacterAvatar(RupopiAvatar.all.first.path);
      await DeviceDataGuard.eraseGuestData();
      await auth.signOut();
      expect(auth.displayName, 'Tamu Rupopi');
      expect(auth.allowanceCycleDay, isNull);
      expect(auth.localAvatarPath, isNull);
    });
  });

  group('foto profil', () {
    test('karakter disimpan dan bisa dihapus', () async {
      final auth = AuthProvider();
      final character = RupopiAvatar.all[4];
      expect(await auth.useCharacterAvatar(character.path), isTrue);
      expect(await auth.useCharacterAvatar('/bukan/karakter.jpg'), isFalse);

      final reopened = AuthProvider();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(reopened.localAvatarPath, character.path);
      await reopened.removeProfilePhoto();
      expect(reopened.localAvatarPath, isNull);
    });

    test('foto lama dicari di folder aplikasi yang baru', () {
      expect(
        RupopiAvatar.photoIn(
          '/var/BARU/Documents',
          '/var/LAMA/Documents/rupopi_avatars/avatar_guest_1.jpg',
        ),
        '/var/BARU/Documents/rupopi_avatars/avatar_guest_1.jpg',
      );
    });
  });

  group('edit profil', () {
    Future<List<(String, String?)>> open(
      WidgetTester tester, {
      String name = 'Sari',
    }) async {
      _usePhone(tester);
      final saved = <(String, String?)>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => EditProfilePage(
                      initialName: name,
                      onSave: ({required name, avatarPath}) async {
                        saved.add((name, avatarPath));
                        return true;
                      },
                    ),
                  ),
                ),
                child: const Text('Buka'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Buka'));
      await tester.pumpAndSettle();
      return saved;
    }

    testWidgets('tidak menyimpan apa pun kalau tidak ada yang berubah', (
      tester,
    ) async {
      final saved = await open(tester);
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(saved, isEmpty);
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      expect(find.text('Buka'), findsOneWidget);
    });

    testWidgets('bertanya sebelum membuang perubahan', (tester) async {
      final saved = await open(tester);
      await tester.enterText(find.byType(TextField), 'Sari Dewi');
      await tester.pump();
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      expect(find.text('Buang perubahan?'), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(saved, [('Sari Dewi', null)]);
      expect(find.text('Buka'), findsOneWidget);
    });

    testWidgets('tamu tanpa nama tetap bisa memilih karakter', (tester) async {
      final saved = await open(tester, name: '');
      await tester.tap(find.bySemanticsLabel('Rupi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(saved, [('', RupopiAvatar.all.first.path)]);
    });
  });

  testWidgets('kesalahan kata sandi muncul di isian yang salah', (
    tester,
  ) async {
    _usePhone(tester);
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: ChangePasswordPage(
          onSave: ({
            required currentPassword,
            required newPassword,
            required confirmPassword,
          }) async {
            calls++;
            return false;
          },
        ),
      ),
    );
    await tester.enterText(find.byType(TextField).at(1), 'rahasia123');
    await tester.enterText(find.byType(TextField).at(2), 'rahasia124');
    await tester.tap(find.text('Perbarui Kata Sandi'));
    await tester.pump();
    AppTextField field(int i) =>
        tester.widgetList<AppTextField>(find.byType(AppTextField)).elementAt(i);
    expect(field(0).errorText, isNotNull);
    expect(field(1).errorText, isNull);
    expect(field(2).errorText, isNotNull);
    expect(calls, 0);
  });

  testWidgets('hapus akun baru bisa ditekan setelah dikonfirmasi', (
    tester,
  ) async {
    _usePhone(tester);
    var deleted = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: DeleteAccountPage(
          needsPassword: true,
          contents: const [('Dompet', 3), ('Catatan', 1148), ('Budget', 0)],
          onDelete: ({required currentPassword}) async {
            deleted++;
            return false;
          },
        ),
      ),
    );
    expect(find.text('1.148'), findsOneWidget);
    expect(find.text('Budget'), findsNothing);
    await tester.tap(find.text('Hapus Akun Permanen'));
    await tester.enterText(find.byType(TextField).first, 'hapus');
    await tester.pump();
    await tester.tap(find.text('Hapus Akun Permanen'));
    expect(deleted, 0);
    await tester.enterText(find.byType(TextField).last, 'rahasia123');
    await tester.pump();
    await tester.tap(find.text('Hapus Akun Permanen'));
    await tester.pump();
    expect(deleted, 1);
  });

  testWidgets('verifikasi email dicek sendiri setelah kembali ke aplikasi', (
    tester,
  ) async {
    final checks = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EmailVerificationCard(
            email: 'sari@contoh.id',
            onSend: () async => true,
            onCheck: ({required isQuiet}) async => checks.add(isQuiet),
          ),
        ),
      ),
    );
    void leaveAndReturn() {
      for (final state in const [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
    }

    leaveAndReturn();
    await tester.pump();
    expect(checks, isEmpty);

    await tester.tap(find.text('Kirim Tautan'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Cek kotak masukmu'), findsOneWidget);
    TextButton resend() =>
        tester.widget(find.widgetWithText(TextButton, 'Kirim ulang'));
    expect(resend().onPressed, isNull);

    leaveAndReturn();
    await tester.pump();
    expect(checks, [true]);
    await tester.pump(EmailVerificationCard.resendDelay);
    expect(resend().onPressed, isNotNull);
  });

  group('di dalam aplikasi', () {
    Future<void> openProfile(WidgetTester tester) async {
      _usePhone(tester);
      await tester.pumpWidget(const RupopiApp());
      await _settle(tester);
      await tester.tap(find.byTooltip('Profil'));
      await _settle(tester);
    }

    testWidgets('nama dan foto tamu langsung tampil di beranda', (
      tester,
    ) async {
      await openProfile(tester);
      await tester.tap(find.byTooltip('Edit profil'));
      await _settle(tester);
      await tester.enterText(find.byType(TextField), 'Sari');
      await tester.tap(find.bySemanticsLabel('Wisudawan'));
      await _settle(tester);
      await tester.tap(find.text('Simpan'));
      await _settle(tester);
      expect(find.text('Sari'), findsOneWidget);
      await tester.tap(find.byTooltip('Beranda'));
      await _settle(tester);
      expect(find.text('Halo, Sari!'), findsOneWidget);
    });

    testWidgets('tanggal gajian di profil dipakai Sisa Aman', (tester) async {
      await openProfile(tester);
      await tester.ensureVisible(find.text('Tanggal Gajian'));
      await tester.pump();
      await tester.tap(find.text('Tanggal Gajian'));
      await _settle(tester);
      await tester.tap(find.text('17'));
      await _settle(tester);
      expect(find.text('Gajian tiap tanggal 17'), findsWidgets);
      final finance = Provider.of<FinanceProvider>(
        tester.element(find.text('Keuanganmu')),
        listen: false,
      );
      expect(finance.nextAllowanceDate, Payday.nextAfter(DateTime.now(), 17));
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('mengulang contoh data harus dipastikan dulu', (tester) async {
      await openProfile(tester);
      final finance = Provider.of<FinanceProvider>(
        tester.element(find.text('Keuanganmu')),
        listen: false,
      );
      await finance.addWallet(
        name: 'Dompet Sari',
        type: WalletType.cash,
        accountSuffix: 'CASH',
        initialBalance: 0,
        theme: WalletCardTheme.mint,
      );
      await _settle(tester);
      Future<void> reset(String answer) async {
        await tester.ensureVisible(find.text('Ulangi Contoh Data'));
        await tester.pump();
        await tester.tap(find.text('Ulangi Contoh Data'));
        await _settle(tester);
        await tester.tap(find.text(answer));
        await _settle(tester);
      }

      bool exists() => finance.wallets.any((w) => w.name == 'Dompet Sari');
      await reset('Batal');
      expect(exists(), isTrue);
      await reset('Ulangi');
      expect(exists(), isFalse);
      await tester.pump(const Duration(seconds: 5));
    });
  });
}
