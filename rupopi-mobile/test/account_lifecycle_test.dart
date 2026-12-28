import 'package:flutter_test/flutter_test.dart';
import 'package:sakuflow/src/components/providers/index.dart';
import 'package:sakuflow/src/data/index.dart';
import 'package:sakuflow/src/lib/firebase_config.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:sign_in_with_apple_platform_interface/sign_in_with_apple_platform_interface.dart';

import 'support/fake_firebase.dart';

/// Lembar "Masuk dengan Apple" tiruan.
class _FakeApple extends SignInWithApplePlatform {
  bool isCancelled = false;
  String? givenName;

  @override
  Future<AuthorizationCredentialAppleID> getAppleIDCredential({
    required List<AppleIDAuthorizationScopes> scopes,
    WebAuthenticationOptions? webAuthenticationOptions,
    String? nonce,
    String? state,
  }) async {
    if (isCancelled) {
      throw const SignInWithAppleAuthorizationException(
        code: AuthorizationErrorCode.canceled,
        message: '',
      );
    }
    return AuthorizationCredentialAppleID(
      userIdentifier: 'apel',
      givenName: givenName,
      familyName: null,
      email: null,
      authorizationCode: 'kode',
      identityToken: 'token',
      state: null,
    );
  }
}

void main() {
  late FakeCloud cloud;
  late FakePhoneCloud phone;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    cloud = FakeCloud();
    phone = await cloud.newPhone();
    FirebaseBootstrap.replaceForTesting(phone.auth, phone.firestore);
  });

  tearDown(() => FirebaseBootstrap.replaceForTesting(null, null));

  AuthProvider openAuth() {
    final auth = AuthProvider();
    // Kabar masuk dan keluar datang sesaat kemudian, jadi ditunggu dulu.
    addTearDown(() async {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      auth.dispose();
    });
    return auth;
  }

  Future<bool> signUp(AuthProvider auth) => auth.signUpWithEmail(
    fullName: 'Penguji Satu',
    email: 'uji@contoh.id',
    password: 'rahasia123',
  );

  Future<bool> erase(
    AuthProvider auth,
    FinanceProvider finance, {
    String? password,
  }) => auth.deleteAccount(
    currentPassword: password,
    onDeleteCloudData: finance.deleteAllCloudDataForCurrentUser,
  );

  test('dari daftar, mencatat, sampai akun dihapus', () async {
    final auth = openAuth();

    // Daftar dan masuk.
    expect(await signUp(auth), isTrue);
    final uid = auth.user!.uid;
    expect(auth.isSignedInCloud, isTrue);
    expect(cloud.docs['users/$uid']!['fullName'], 'Penguji Satu');
    expect(cloud.docs['users/$uid']!['planTier'], 'free');

    // Dompet, catatan, tabungan.
    final finance = FinanceProvider();
    await finance.initialize();
    final wallet = await finance.addWallet(
      name: 'Dompet Uji',
      type: WalletType.cash,
      accountSuffix: '',
      initialBalance: 500000,
      theme: WalletCardTheme.mint,
    );
    await finance.addTransaction(
      walletId: wallet.id,
      title: 'Belanja',
      categoryId: 'groceries',
      type: TransactionType.expense,
      amount: 90000,
      discountAmount: 10000,
    );
    await finance.addTransaction(
      walletId: wallet.id,
      title: 'Gaji',
      categoryId: 'salary',
      type: TransactionType.income,
      amount: 1000000,
    );
    final goal = await finance.addSavingsGoal(
      title: 'Dana Darurat',
      targetAmount: 1000000,
      colorHex: '#FFC546',
      iconKey: 'shield',
    );
    await finance.contributeToSavingsGoal(
      goalId: goal.id,
      walletId: wallet.id,
      amount: 50000,
    );

    // Muncul di HP lain dengan ringkasan yang sama.
    final otherPhone = await cloud.newPhone();
    await otherPhone.auth.signInWithEmailAndPassword(
      email: 'uji@contoh.id',
      password: 'rahasia123',
    );
    final other = FinanceProvider(
      repository: FinanceRepository(
        firestore: otherPhone.firestore,
        auth: otherPhone.auth,
      ),
    );
    await other.initialize();
    expect(other.walletsById[wallet.id]!.balance, 1360000);
    expect(other.transactions, hasLength(3));
    expect(other.currentMonthIncome, finance.currentMonthIncome);
    expect(other.currentMonthExpense, finance.currentMonthExpense);
    expect(other.currentMonthIncome, 1000000);

    // Hapus akun: tidak ada satu dokumen pun yang tertinggal.
    phone.account!.signedInLongAgo = true;
    expect(await erase(auth, finance, password: 'rahasia123'), isTrue);
    expect(cloud.pathsUnder('users/$uid'), isEmpty);
    expect(cloud.accounts, isEmpty);
    expect(auth.isSignedInCloud, isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys().where((k) => k.contains(uid)), isEmpty);
  });

  test('nama dari Apple dipakai, karena hanya diberikan satu kali', () async {
    SignInWithApplePlatform.instance = _FakeApple()..givenName = 'Rani';
    final auth = openAuth();
    expect(await auth.signInWithApple(), isTrue);
    expect(cloud.docs['users/${auth.user!.uid}']!['fullName'], 'Rani');
    expect(cloud.docs['users/${auth.user!.uid}']!['authProvider'], 'apple');
  });

  test('menyimpan profil tanpa sinyal tidak macet, lalu menyusul', () async {
    final auth = openAuth();
    await signUp(auth);
    phone.goOffline();
    expect(
      await auth
          .updateProfile(fullName: 'Nama Baru')
          .timeout(const Duration(seconds: 6)),
      isTrue,
    );
    expect(auth.displayName, 'Nama Baru');
    await phone.goOnline();
    expect(cloud.docs['users/${auth.user!.uid}']!['fullName'], 'Nama Baru');
  });

  group('hapus akun yang tidak jadi', () {
    Future<(AuthProvider, FinanceProvider)> ready({
      List<String> providers = const ['password'],
    }) async {
      final auth = openAuth();
      await signUp(auth);
      phone.account!.providers
        ..clear()
        ..addAll(providers);
      phone.account!.signedInLongAgo = true;
      final finance = FinanceProvider();
      await finance.initialize();
      return (auth, finance);
    }

    test('kata sandi salah: catatan tetap utuh', () async {
      final (auth, finance) = await ready();
      final before = cloud.docs.length;
      expect(await erase(auth, finance, password: 'salah1234'), isFalse);
      expect(cloud.docs, hasLength(before));
      expect(auth.errorMessage, isNotNull);
    });

    test('kata sandi kosong: catatan tetap utuh', () async {
      final (auth, finance) = await ready();
      final before = cloud.docs.length;
      expect(await erase(auth, finance, password: ''), isFalse);
      expect(cloud.docs, hasLength(before));
      expect(cloud.accounts, hasLength(1));
    });

    test('akun Apple memastikan orangnya dulu, baru menghapus', () async {
      final apple = _FakeApple();
      SignInWithApplePlatform.instance = apple;
      final (auth, finance) = await ready(providers: ['apple.com']);
      final account = phone.account!;
      final before = cloud.docs.length;

      apple.isCancelled = true;
      expect(await erase(auth, finance), isFalse);
      expect(cloud.docs, hasLength(before));
      expect(cloud.accounts, hasLength(1));

      apple.isCancelled = false;
      expect(await erase(auth, finance), isTrue);
      expect(cloud.docs, isEmpty);
      expect(cloud.accounts, isEmpty);
      expect(account.appleTokenRevoked, isTrue);
    });
  });
}
