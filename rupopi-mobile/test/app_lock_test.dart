import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/main.dart';
import 'package:sakuflow/src/components/providers/index.dart';
import 'package:sakuflow/src/components/organisms/transaction_calculator_sheet.dart';
import 'package:sakuflow/src/data/wallet_model.dart';
import 'package:sakuflow/src/lib/biometric_service.dart';
import 'package:sakuflow/src/lib/device_data_guard.dart';
import 'package:sakuflow/src/lib/pin_secret.dart';
import 'package:sakuflow/src/lib/recents_privacy_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _pin = '482915';

class _FakeBiometrics extends BiometricService {
  _FakeBiometrics({
    this.kind = BiometricKind.fingerprint,
    this.result = BiometricResult.success,
  });

  BiometricKind kind;
  BiometricResult result;
  int prompts = 0;
  void Function()? whileOpen;

  @override
  Future<BiometricKind> availableKind() async => kind;

  @override
  Future<BiometricResult> authenticate({required String reason}) async {
    prompts++;
    whileOpen?.call();
    return result;
  }
}

class _FakeRecents extends RecentsPrivacyService {
  _FakeRecents({this.supported = false});

  final bool supported;
  bool hidden = false;

  @override
  Future<bool> setHidden(bool hidden) async {
    this.hidden = hidden;
    return supported;
  }
}

class _Clock {
  DateTime now = DateTime(2026, 12, 24, 9);
  DateTime call() => now;
  void pass(Duration d) => now = now.add(d);
}

AppLockProvider _makeLock({
  BiometricService? biometrics,
  RecentsPrivacyService? recents,
  _Clock? clock,
}) =>
    AppLockProvider(
      biometrics: biometrics ?? _FakeBiometrics(kind: BiometricKind.none),
      recents: recents ?? _FakeRecents(),
      pinIterations: 4,
      clock: (clock ?? _Clock()).call,
    );

void _leave(AppLockProvider lock) {
  lock
    ..handleLifecycle(AppLifecycleState.inactive)
    ..handleLifecycle(AppLifecycleState.hidden)
    ..handleLifecycle(AppLifecycleState.paused);
}

void _return(AppLockProvider lock) {
  lock
    ..handleLifecycle(AppLifecycleState.hidden)
    ..handleLifecycle(AppLifecycleState.inactive)
    ..handleLifecycle(AppLifecycleState.resumed);
}

Future<void> _typePin(WidgetTester tester, String pin) async {
  for (final digit in pin.split('')) {
    await tester.tap(find.byKey(ValueKey('pin-$digit')));
    await tester.pump(const Duration(milliseconds: 20));
  }
  await tester.pump(const Duration(milliseconds: 120));
  await tester.pump(const Duration(milliseconds: 900));
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

void _usePhone(WidgetTester tester, {Size size = const Size(360, 780)}) {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PinSecret', () {
    test('tidak menyimpan angka PIN dan hanya cocok dengan PIN yang sama', () {
      final secret = PinSecret.create(_pin, iterations: 3);
      final raw = secret.encode();
      expect(raw.contains(_pin), isFalse);
      final restored = PinSecret.decode(raw)!;
      expect(restored.matches(_pin), isTrue);
      expect(restored.matches('482916'), isFalse);
      expect(restored.matches(''), isFalse);
      // Garam acak: PIN yang sama tidak menghasilkan catatan yang sama.
      expect(PinSecret.create(_pin, iterations: 3).encode(), isNot(raw));
    });

    test('sama dengan vektor uji PBKDF2-HMAC-SHA256 yang dikenal', () {
      // RFC 7914, bagian 11: password "passwd", salt "salt", 1 putaran.
      final known = PinSecret.decode(
        '1.c2FsdA==.VawEblbjCJ/sFpHCJUS2BflBhSFt3gRl5oudV8INrLw=',
      );
      expect(known, isNotNull);
      expect(known!.matches('passwd'), isTrue);

      // 1.000 putaran, dihitung dengan hashlib.pbkdf2_hmac di Python.
      const python =
          '1000.cnVwb3BpLWdhcmFtLXVqaQ==.3Oh6b7m+x23apzJ6y67St41KYcecy1w3nbf6JDQ9dq0=';
      expect(PinSecret.decode(python)!.matches(_pin), isTrue);
    });

    test('catatan rusak dibaca sebagai tidak ada', () {
      for (final raw in [null, '', 'a.b', 'x.y.z', '0.AAAA.AAAA', '5..']) {
        expect(PinSecret.decode(raw), isNull, reason: '$raw');
      }
    });

    test('menolak PIN yang mudah ditebak', () {
      for (final pin in ['000000', '123456', '987654', '121212', '456456']) {
        expect(PinSecret.isEasyToGuess(pin), isTrue, reason: pin);
      }
      for (final pin in [_pin, '135790', '112358', '200618']) {
        expect(PinSecret.isEasyToGuess(pin), isFalse, reason: pin);
      }
    });
  });

  group('AppLockProvider', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('mati secara bawaan dan terkunci lagi setiap aplikasi dibuka',
        () async {
      final first = _makeLock();
      await first.load();
      expect(first.isReady, isTrue);
      expect(first.isEnabled, isFalse);
      expect(first.isLocked, isFalse);

      await first.enable(_pin);
      expect(first.isLocked, isFalse, reason: 'baru saja dibuat pemiliknya');

      final second = _makeLock();
      await second.load();
      expect(second.isLocked, isTrue);
      expect(await second.unlockWithPin('000001'), PinCheck.wrong);
      expect(second.isLocked, isTrue);
      expect(await second.unlockWithPin(_pin), PinCheck.ok);
      expect(second.isLocked, isFalse);
    });

    test('salah lima kali harus menunggu, dan jedanya bertahan', () async {
      final clock = _Clock();
      final lock = _makeLock(clock: clock);
      await lock.enable(_pin);

      for (var i = 0; i < 4; i++) {
        expect(await lock.verifyPin('111112'), PinCheck.wrong);
      }
      expect(lock.attemptsLeft, 1);
      expect(await lock.verifyPin('111112'), PinCheck.lockedOut);
      expect(lock.pauseLeft, const Duration(seconds: 30));
      expect(await lock.verifyPin(_pin), PinCheck.lockedOut);

      // Menutup lalu membuka aplikasi tidak menghapus jeda.
      final reopened = _makeLock(clock: clock);
      await reopened.load();
      expect(await reopened.unlockWithPin(_pin), PinCheck.lockedOut);

      // Memundurkan jam juga tidak memperpanjang atau menghapusnya.
      clock.pass(const Duration(hours: -5));
      expect(reopened.pauseLeft, const Duration(seconds: 30));
      clock.pass(const Duration(hours: 5, seconds: 31));

      expect(await reopened.verifyPin('111112'), PinCheck.lockedOut);
      expect(reopened.pauseLeft, const Duration(minutes: 1));
      clock.pass(const Duration(seconds: 61));
      expect(await reopened.unlockWithPin(_pin), PinCheck.ok);
      expect(reopened.attemptsLeft, 5);
    });

    test('mengikuti pilihan waktu saat ditinggal', () async {
      final clock = _Clock();
      final lock = _makeLock(clock: clock);
      await lock.enable(_pin);

      _leave(lock);
      expect(lock.isCovered, isTrue);
      clock.pass(const Duration(seconds: 59));
      _return(lock);
      expect(lock.isLocked, isFalse);
      expect(lock.isCovered, isFalse);

      _leave(lock);
      clock.pass(const Duration(seconds: 60));
      _return(lock);
      expect(lock.isLocked, isTrue);
      await lock.unlockWithPin(_pin);

      // Jam HP dimundurkan saat aplikasi ditinggal.
      _leave(lock);
      clock.pass(const Duration(hours: -1));
      _return(lock);
      expect(lock.isLocked, isTrue);
      await lock.unlockWithPin(_pin);

      await lock.setDelay(AppLockDelay.immediately);
      _leave(lock);
      _return(lock);
      expect(lock.isLocked, isTrue);

      final reopened = _makeLock();
      await reopened.load();
      expect(reopened.delay, AppLockDelay.immediately);
    });

    test('layar ditutup saat ditinggal kecuali sistem sudah menyembunyikannya',
        () async {
      final iphone = _makeLock();
      await iphone.enable(_pin);
      iphone.handleLifecycle(AppLifecycleState.inactive);
      expect(iphone.isCovered, isTrue);
      expect(iphone.isLocked, isFalse);
      iphone.handleLifecycle(AppLifecycleState.resumed);
      expect(iphone.isCovered, isFalse);

      final recents = _FakeRecents(supported: true);
      final android = _makeLock(recents: recents);
      await android.enable(_pin);
      expect(recents.hidden, isTrue);
      android.handleLifecycle(AppLifecycleState.inactive);
      expect(android.isCovered, isFalse);
      await android.disable();
      expect(recents.hidden, isFalse);
    });

    test('dialog sidik jari muncul sekali dan tidak menutup layar', () async {
      final sensor = _FakeBiometrics();
      final lock = _makeLock(biometrics: sensor);
      await lock.enable(_pin);
      expect(lock.canUseBiometric, isFalse, reason: 'harus dinyalakan dulu');
      expect(await lock.setBiometricEnabled(true), BiometricResult.success);
      expect(sensor.prompts, 1);

      final reopened = _makeLock(biometrics: sensor);
      await reopened.load();
      expect(reopened.canUseBiometric, isTrue);
      expect(reopened.takeBiometricPrompt(), isTrue);
      expect(reopened.takeBiometricPrompt(), isFalse);

      sensor.whileOpen = () {
        reopened.handleLifecycle(AppLifecycleState.inactive);
        expect(reopened.isCovered, isFalse);
        reopened.handleLifecycle(AppLifecycleState.resumed);
      };
      sensor.result = BiometricResult.cancelled;
      await reopened.unlockWithBiometric();
      expect(reopened.isLocked, isTrue);
      sensor.result = BiometricResult.success;
      await reopened.unlockWithBiometric();
      expect(reopened.isLocked, isFalse);
    });

    test('gagal memindai berarti sidik jari tidak jadi aktif', () async {
      final sensor = _FakeBiometrics(result: BiometricResult.cancelled);
      final lock = _makeLock(biometrics: sensor);
      await lock.enable(_pin);
      await lock.setBiometricEnabled(true);
      expect(lock.canUseBiometric, isFalse);
    });

    test('lupa PIN hanya pulih lewat akun yang sama setelah masuk ulang',
        () async {
      final lock = _makeLock();
      await lock.enable(_pin, recoveryUid: 'avi');

      final reopened = _makeLock();
      await reopened.load();
      await reopened.handleAccount('avi');
      expect(reopened.isEnabled, isTrue, reason: 'sesi lama bukan bukti');

      await reopened.markAwaitingRelogin();
      await reopened.handleAccount(null);
      await reopened.handleAccount('orang-lain');
      expect(reopened.isLocked, isTrue);
      expect(reopened.recoveryUid, 'avi');

      await reopened.handleAccount('avi');
      expect(reopened.isEnabled, isFalse);
      expect(reopened.takeNeedsNewPin(), isTrue);
      expect(reopened.takeNeedsNewPin(), isFalse);

      final afterwards = _makeLock();
      await afterwards.load();
      expect(afterwards.isEnabled, isFalse);
    });

    test('PIN mode tamu tidak bisa ditandai untuk masuk ulang', () async {
      final lock = _makeLock();
      await lock.enable(_pin);
      final reopened = _makeLock();
      await reopened.load();
      await reopened.markAwaitingRelogin();
      expect(reopened.isAwaitingRelogin, isFalse);
      await reopened.handleAccount('avi');
      expect(reopened.isLocked, isTrue);
      expect(reopened.recoveryUid, isNull);
    });
  });

  group('DeviceDataGuard', () {
    test('memasang ulang di iPhone memutus sesi lama, pembaruan tidak',
        () async {
      var signOuts = 0;
      Future<void> signOut() async => signOuts++;

      SharedPreferences.setMockInitialValues({});
      expect(
        await DeviceDataGuard.signOutAfterReinstall(
          isIos: true,
          signOut: signOut,
        ),
        isTrue,
      );
      await DeviceDataGuard.signOutAfterReinstall(
        isIos: true,
        signOut: signOut,
      );
      expect(signOuts, 1);

      SharedPreferences.setMockInitialValues({'rupopi_lama': 'ada'});
      await DeviceDataGuard.signOutAfterReinstall(
        isIos: true,
        signOut: signOut,
      );
      SharedPreferences.setMockInitialValues({});
      await DeviceDataGuard.signOutAfterReinstall(
        isIos: false,
        signOut: signOut,
      );
      expect(signOuts, 1);
    });

    test('hanya catatan tamu yang dihapus', () async {
      SharedPreferences.setMockInitialValues({
        'sakuflow_local_snapshot_v2': 'a',
        'rupopi_local_snapshot_guest_v3': 'b',
        'rupopi_local_avatar_path_v1_guest': 'c',
        'rupopi_notif_history_v1_guest_demo': 'd',
        'rupopi_local_snapshot_uid_avi': 'e',
        'rupopi_notif_history_v1_avi': 'f',
      });
      await DeviceDataGuard.eraseGuestData();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), {
        'rupopi_local_snapshot_uid_avi',
        'rupopi_notif_history_v1_avi',
      });
    });
  });

  group('Di dalam aplikasi', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    Future<void> openAccount(WidgetTester tester) async {
      await tester.tap(find.text('Profil').last);
      await _settle(tester);
      await tester.ensureVisible(find.text('Kunci Aplikasi'));
      await tester.pump();
      await tester.tap(find.text('Kunci Aplikasi'));
      await _settle(tester);
    }

    testWidgets('membuat PIN, terkunci, salah, lalu terbuka lagi',
        (tester) async {
      _usePhone(tester);
      final clock = _Clock();
      final lock = _makeLock(clock: clock);
      await lock.load();
      await tester.pumpWidget(RupopiApp(appLock: lock));
      await _settle(tester);
      expect(find.text('Total saldo'), findsOneWidget);

      await openAccount(tester);
      expect(find.text('Buat PIN'), findsOneWidget);
      expect(find.textContaining('Di mode tamu'), findsOneWidget);

      await _typePin(tester, '123456');
      expect(find.textContaining('mudah ditebak'), findsOneWidget);
      await _typePin(tester, _pin);
      expect(find.text('Ketik sekali lagi'), findsOneWidget);
      await _typePin(tester, '482910');
      expect(find.textContaining('PIN tidak sama'), findsOneWidget);
      expect(lock.isEnabled, isFalse);
      await _typePin(tester, _pin);
      await _typePin(tester, _pin);
      await _settle(tester);
      expect(lock.isEnabled, isTrue);
      expect(find.text('Kunci aplikasi aktif'), findsOneWidget);
      expect(find.text('PIN aktif'), findsOneWidget);

      _leave(lock);
      clock.pass(const Duration(minutes: 2));
      _return(lock);
      await _settle(tester);
      expect(find.text('Masukkan PIN'), findsOneWidget);
      expect(find.text('Profil'), findsNothing);
      expect(find.text('Kunci Aplikasi'), findsNothing);

      await _typePin(tester, '482910');
      expect(find.text('PIN salah. Coba lagi.'), findsOneWidget);
      await _typePin(tester, _pin);
      await _settle(tester);
      expect(find.text('Masukkan PIN'), findsNothing);
      expect(find.text('Kunci Aplikasi'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tombol kembali tidak menembus kunci', (tester) async {
      _usePhone(tester);
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          calls.add(call.method);
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final clock = _Clock();
      final lock = _makeLock(clock: clock);
      await lock.enable(_pin);
      await lock.load();
      await tester.pumpWidget(RupopiApp(appLock: lock));
      await _settle(tester);
      await _typePin(tester, _pin);
      await _settle(tester);

      await tester.tap(find.text('Catat').first);
      await _settle(tester);
      expect(find.byType(TransactionCalculatorSheet), findsOneWidget);

      _leave(lock);
      clock.pass(const Duration(minutes: 9));
      _return(lock);
      await _settle(tester);
      expect(find.byType(TransactionCalculatorSheet), findsNothing);

      calls.clear();
      await tester.binding.handlePopRoute();
      await _settle(tester);
      expect(calls, contains('SystemNavigator.pop'));

      // Lembar "Lupa PIN" ditutup dulu sebelum aplikasi ditinggalkan.
      await tester.tap(find.text('Lupa PIN?'));
      await _settle(tester);
      expect(find.text('Hapus Catatan Tamu'), findsOneWidget);
      calls.clear();
      await tester.binding.handlePopRoute();
      await _settle(tester);
      expect(calls, isNot(contains('SystemNavigator.pop')));
      expect(find.text('Hapus Catatan Tamu'), findsNothing);

      await _typePin(tester, _pin);
      await _settle(tester);
      expect(
        find.byType(TransactionCalculatorSheet),
        findsOneWidget,
        reason: 'isian yang sedang dibuka tidak hilang',
      );
    });

    testWidgets('ketukan notifikasi dan widget menunggu kunci terbuka',
        (tester) async {
      final lock = _makeLock();
      await lock.enable(_pin);
      await lock.load();
      final opened = <String>[];
      lock
        ..runWhenUnlocked(() => opened.add('lama'))
        ..runWhenUnlocked(() => opened.add('baru'));
      await tester.pump();
      expect(opened, isEmpty);
      await lock.unlockWithPin(_pin);
      await tester.pump();
      expect(opened, ['baru']);

      // Widget bisa mengirim ketukan sebelum aplikasi kembali aktif.
      _leave(lock);
      lock.runWhenUnlocked(() => opened.add('cepat'));
      expect(opened, ['baru']);
      _return(lock);
      await tester.pump();
      expect(opened, ['baru', 'cepat']);
      lock.runWhenUnlocked(() => opened.add('langsung'));
      expect(opened.last, 'langsung');
    });

    testWidgets('jeda menampilkan hitung mundur dan mematikan papan angka',
        (tester) async {
      _usePhone(tester);
      final clock = _Clock();
      final lock = _makeLock(clock: clock);
      await lock.enable(_pin);
      await lock.load();
      await tester.pumpWidget(RupopiApp(appLock: lock));
      await _settle(tester);
      for (var i = 0; i < 5; i++) {
        await _typePin(tester, '777778');
      }
      expect(find.text('Istirahat sebentar'), findsOneWidget);
      expect(find.textContaining('0:30'), findsOneWidget);
      await _typePin(tester, _pin);
      expect(lock.isLocked, isTrue);

      clock.pass(const Duration(seconds: 31));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Masukkan PIN'), findsOneWidget);
      await _typePin(tester, _pin);
      await _settle(tester);
      expect(find.text('Total saldo'), findsOneWidget);
    });

    testWidgets('sidik jari membuka kunci tanpa mengetik', (tester) async {
      _usePhone(tester);
      final sensor = _FakeBiometrics();
      final setup = _makeLock(biometrics: sensor);
      await setup.enable(_pin);
      await setup.setBiometricEnabled(true);
      sensor
        ..prompts = 0
        ..result = BiometricResult.cancelled;

      final lock = _makeLock(biometrics: sensor);
      await lock.load();
      await tester.pumpWidget(RupopiApp(appLock: lock));
      await _settle(tester);
      expect(sensor.prompts, 1, reason: 'muncul sendiri satu kali');
      expect(find.text('Masukkan PIN'), findsOneWidget);

      sensor.result = BiometricResult.success;
      await tester.tap(find.byKey(const ValueKey('pin-biometrik')));
      await _settle(tester);
      expect(find.text('Total saldo'), findsOneWidget);
    });

    testWidgets('sensor yang telat siap tetap ditawarkan', (tester) async {
      _usePhone(tester);
      final sensor = _FakeBiometrics();
      final setup = _makeLock(biometrics: sensor);
      await setup.enable(_pin);
      await setup.setBiometricEnabled(true);
      sensor
        ..prompts = 0
        ..kind = BiometricKind.none;

      final lock = _makeLock(biometrics: sensor);
      await lock.load();
      expect(lock.canUseBiometric, isFalse);
      sensor.kind = BiometricKind.fingerprint;
      await tester.pumpWidget(RupopiApp(appLock: lock));
      await _settle(tester);
      expect(sensor.prompts, 1);
      expect(find.text('Total saldo'), findsOneWidget);
    });

    testWidgets('pengaturan: ganti waktu, nyalakan sensor, lalu matikan',
        (tester) async {
      _usePhone(tester);
      final lock = _makeLock(biometrics: _FakeBiometrics());
      await lock.load();
      await lock.enable(_pin);
      await tester.pumpWidget(RupopiApp(appLock: lock));
      await _settle(tester);
      await openAccount(tester);

      await tester.tap(find.text('Langsung'));
      await tester.pump();
      expect(lock.delay, AppLockDelay.immediately);
      await tester.tap(find.byType(Switch).first);
      await _settle(tester);
      expect(lock.canUseBiometric, isTrue);

      await tester.tap(find.text('Matikan Kunci'));
      await _settle(tester);
      expect(lock.isEnabled, isTrue, reason: 'harus memasukkan PIN dulu');
      await _typePin(tester, _pin);
      await _settle(tester);
      expect(lock.isEnabled, isFalse);
      expect(find.text('Lindungi catatanmu dengan PIN'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      expect(tester.takeException(), isNull);
    });

    testWidgets('lupa PIN di mode tamu menghapus catatan setelah HAPUS',
        (tester) async {
      _usePhone(tester);
      final lock = _makeLock();
      await lock.enable(_pin);
      await lock.load();
      await tester.pumpWidget(RupopiApp(appLock: lock));
      await _settle(tester);
      final finance = tester
          .element(find.byType(MaterialApp))
          .read<FinanceProvider>();
      final fresh = finance.transactions.length;
      final wallets = finance.wallets.length;
      await finance.addWallet(
        name: 'Rahasia',
        type: WalletType.bank,
        accountSuffix: '1111',
        theme: WalletCardTheme.blue,
        initialBalance: 5000000,
      );
      expect(finance.wallets.length, wallets + 1);

      await tester.tap(find.text('Lupa PIN?'));
      await _settle(tester);
      await tester.tap(find.text('Hapus Catatan Tamu'));
      await _settle(tester);
      expect(find.text('Ketik kata HAPUS dengan benar.'), findsOneWidget);
      expect(lock.isLocked, isTrue);

      await tester.enterText(find.byType(EditableText), 'hapus');
      await tester.tap(find.text('Hapus Catatan Tamu'));
      await _settle(tester);
      expect(lock.isEnabled, isFalse);
      expect(finance.wallets.length, wallets);
      expect(finance.transactions.length, fresh);
      expect(find.text('Total saldo'), findsOneWidget);
    });

    for (final (size, scale) in [
      (const Size(320, 568), 1.0),
      (const Size(360, 640), 1.6),
      (const Size(780, 360), 1.0),
      (const Size(820, 1180), 1.0),
    ]) {
      testWidgets(
          'muat di layar ${size.width.toInt()}x${size.height.toInt()} skala $scale',
          (tester) async {
        _usePhone(tester, size: size);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final lock = _makeLock();
        await lock.enable(_pin);
        await lock.load();
        await tester.pumpWidget(RupopiApp(appLock: lock));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byKey(const ValueKey('pin-0')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
