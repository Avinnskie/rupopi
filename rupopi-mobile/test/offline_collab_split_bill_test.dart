import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuflow/src/components/molecules/index.dart';
import 'package:sakuflow/src/components/providers/index.dart';
import 'package:sakuflow/src/data/index.dart';
import 'package:sakuflow/src/lib/index.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_firebase.dart';
import 'support/fake_shared_wallets.dart' show sharedTx;

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
  });

  group('Mode Offline & Antrean Sinkronisasi', () {
    test(
      'mode offline manual menyimpan catatan di perangkat lalu menyinkronkan saat online kembali',
      () async {
        final cloud = FakeCloud();
        final phone = await cloud.newPhone();
        final cred = await phone.auth.createUserWithEmailAndPassword(
          email: 'offline@contoh.id',
          password: 'rahasia123',
        );
        final uid = cred.user!.uid;

        final app = FinanceProvider(
          repository: FinanceRepository(
            firestore: phone.firestore,
            auth: phone.auth,
          ),
        );
        await app.initialize();
        await app.updateWalletBalance('starter-bank', 500000);
        expect(app.isOffline, isFalse);
        expect(app.pendingSyncCount, 0);

        // Nyalakan Mode Offline secara eksplisit.
        await app.setManualOfflineMode(true);
        expect(app.isManualOfflineMode, isTrue);
        expect(app.isOffline, isTrue);
        expect(phone.isOnline, isFalse);

        // Catat transaksi saat offline -> tidak memblokir UI, masuk antrean.
        await app.addTransaction(
          walletId: 'starter-bank',
          title: 'Kopi Kereta',
          categoryId: 'food',
          type: TransactionType.expense,
          amount: 35000,
        );
        expect(app.transactions, hasLength(1));
        expect(app.walletsById['starter-bank']!.balance, 465000);
        expect(app.pendingSyncCount, greaterThanOrEqualTo(1));
        expect(cloud.pathsUnder('users/$uid/transactions'), isEmpty);

        // Restart aplikasi dalam kondisi Mode Offline -> data lengkap langsung terbuka!
        final reopened = FinanceProvider(
          repository: FinanceRepository(
            firestore: phone.firestore,
            auth: phone.auth,
          ),
        );
        await reopened.initialize();
        expect(reopened.isManualOfflineMode, isTrue);
        expect(reopened.isOffline, isTrue);
        expect(reopened.transactions.single.title, 'Kopi Kereta');
        expect(reopened.walletsById['starter-bank']!.balance, 465000);

        // Matikan Mode Offline -> antrean terkirim ke cloud dan saldo konsisten.
        await reopened.setManualOfflineMode(false);
        expect(reopened.isManualOfflineMode, isFalse);
        expect(reopened.isOffline, isFalse);
        expect(phone.isOnline, isTrue);
        expect(cloud.pathsUnder('users/$uid/transactions'), hasLength(1));
        expect(cloud.docs['users/$uid/wallets/starter-bank']!['balance'], 465000);
      },
    );

    testWidgets('OfflineSyncBanner tampil jujur saat offline & saat ada antrean', (
      tester,
    ) async {
      var disabledOffline = false;
      var synced = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                OfflineSyncBanner(
                  isOffline: true,
                  isManualOffline: true,
                  pendingCount: 3,
                  onDisableOfflineTap: () => disabledOffline = true,
                ),
                OfflineSyncBanner(
                  isOffline: false,
                  isManualOffline: false,
                  pendingCount: 2,
                  onSyncTap: () => synced = true,
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Mode offline aktif'), findsOneWidget);
      expect(find.text('3 perubahan tersimpan aman di perangkat'), findsOneWidget);
      expect(find.text('Menunggu sinkronisasi'), findsOneWidget);
      expect(find.text('2 perubahan tersimpan aman di perangkat'), findsOneWidget);

      await tester.tap(find.text('Onlinekan'));
      await tester.tap(find.text('Sinkronkan'));
      expect(disabledOffline, isTrue);
      expect(synced, isTrue);
    });
  });

  group('Perbaikan Collab Dompet Lintas Perangkat', () {
    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 10));

    test(
      'perangkat B langsung melihat dompet begitu gabung (tanpa race "sudah tidak ada") & otomatis pulih sesudah refresh token sesi',
      () async {
        final cloud = FakeCloud();
        final phoneA = await cloud.newPhone();
        final phoneB = await cloud.newPhone();

        await phoneA.auth.createUserWithEmailAndPassword(
          email: 'owner@contoh.id',
          password: 'rahasia123',
        );
        await phoneB.auth.createUserWithEmailAndPassword(
          email: 'partner@contoh.id',
          password: 'rahasia123',
        );

        final providerA = SharedWalletProvider(
          store: FirestoreSharedWalletStore(
            firestore: phoneA.firestore,
            auth: phoneA.auth,
          ),
        );
        addTearDown(providerA.dispose);

        // Simulasikan perangkat B awalnya ditolak (seperti sebelum customToken
        // closed beta selesai ditukar).
        cloud.rejects = (path, _) => path.startsWith('shared_wallets');
        final providerB = SharedWalletProvider(
          store: FirestoreSharedWalletStore(
            firestore: phoneB.firestore,
            auth: phoneB.auth,
          ),
        );
        addTearDown(providerB.dispose);
        await settle();

        // Buka akses (sesi beta aktif) lalu picu token refresh di perangkat B.
        cloud.rejects = null;
        phoneB.emitTokenRefresh();
        await settle();
        expect(providerB.status, SharedWalletStatus.ready);

        // Perangkat A membuat dompet bersama & kode undangan.
        final wallet = await providerA.create(
          name: 'Liburan Jogja',
          theme: WalletCardTheme.blue,
          balance: 2000000,
          myName: 'Avin',
        );
        final invite = await providerA.invite(wallet.id);

        // Perangkat B bergabung -> SEGERA sesudah `join` (tanpa delay ekstra),
        // `byId(wallet.id)` sudah terisi sehingga SharedWalletPage tidak salah
        // menampilkan "Kamu sudah tidak ada di dompet ini."
        final found = await providerB.lookUp(invite.spaced);
        await providerB.join(found, myName: 'Dina');
        expect(providerB.byId(wallet.id), isNotNull);
        expect(providerB.byId(wallet.id)!.memberIds, hasLength(2));
        expect(providerB.status, SharedWalletStatus.ready);
      },
    );

    test(
      'catatan dompet bersama saat perangkat B offline langsung tampil di daftar B & konvergen dengan perangkat A saat online',
      () async {
        final cloud = FakeCloud();
        final phoneA = await cloud.newPhone();
        final phoneB = await cloud.newPhone();

        await phoneA.auth.createUserWithEmailAndPassword(
          email: 'a@contoh.id',
          password: 'rahasia123',
        );
        await phoneB.auth.createUserWithEmailAndPassword(
          email: 'b@contoh.id',
          password: 'rahasia123',
        );

        final providerA = SharedWalletProvider(
          store: FirestoreSharedWalletStore(
            firestore: phoneA.firestore,
            auth: phoneA.auth,
          ),
        );
        final providerB = SharedWalletProvider(
          store: FirestoreSharedWalletStore(
            firestore: phoneB.firestore,
            auth: phoneB.auth,
          ),
        );
        addTearDown(providerA.dispose);
        addTearDown(providerB.dispose);
        await settle();

        final wallet = await providerA.create(
          name: 'Kas Rumah',
          theme: WalletCardTheme.mint,
          balance: 1000000,
          myName: 'A',
        );
        final invite = await providerA.invite(wallet.id);
        await providerB.join(
          await providerB.lookUp(invite.spaced),
          myName: 'B',
        );
        await settle();

        // Perangkat B mencatat pengeluaran saat offline.
        phoneB.goOffline();
        await providerB.record(wallet.id, sharedTx('off_b1', amount: 75000));
        await settle();
        expect(providerB.byId(wallet.id)!.balance, 925000);
        // Sebelum perbaikan, snapshot cache offline dibuang sehingga daftar B
        // kosong walau saldo sudah berkurang!
        expect(
          providerB.entriesOf(wallet.id).map((e) => e.transaction.id),
          contains('off_b1'),
        );
        expect(providerB.pendingWriteCount, greaterThanOrEqualTo(1));

        // Perangkat A mencatat serentak saat online, lalu B kembali online.
        await providerA.record(wallet.id, sharedTx('on_a1', amount: 125000));
        await phoneB.goOnline();
        await settle();

        expect(providerA.byId(wallet.id)!.balance, 800000);
        expect(providerB.byId(wallet.id)!.balance, 800000);
        expect(providerA.entriesOf(wallet.id), hasLength(2));
        expect(providerB.entriesOf(wallet.id), hasLength(2));
        expect(providerB.pendingWriteCount, 0);
      },
    );

    test(
      'transfer dompet bersama -> pribadi yang gagal di sisi pribadi melakukan kompensasi otomatis',
      () async {
        final cloud = FakeCloud();
        final phone = await cloud.newPhone();
        await phone.auth.createUserWithEmailAndPassword(
          email: 'xfer@contoh.id',
          password: 'rahasia123',
        );

        final shared = SharedWalletProvider(
          store: FirestoreSharedWalletStore(
            firestore: phone.firestore,
            auth: phone.auth,
          ),
        );
        addTearDown(shared.dispose);
        final finance = FinanceProvider(
          repository: FinanceRepository(
            firestore: phone.firestore,
            auth: phone.auth,
          ),
          shared: shared,
        );
        await finance.initialize();
        await settle();

        final sharedWallet = await shared.create(
          name: 'Dana Liburan',
          theme: WalletCardTheme.yellow,
          balance: 1000000,
          myName: 'Avin',
        );
        await settle();

        // Gagalkan penulisan ke koleksi transaksi pribadi saja.
        cloud.rejects = (path, _) => path.contains('/transactions/');
        await expectLater(
          finance.addTransaction(
            walletId: sharedWallet.id,
            destinationWalletId: 'starter-bank',
            title: 'Tarik dana',
            categoryId: 'other_expense',
            type: TransactionType.transfer,
            amount: 200000,
          ),
          throwsA(isA<SaveFailure>()),
        );
        cloud.rejects = null;
        await settle();

        // Saldo dompet bersama dikembalikan ke 1.000.000 oleh kompensasi!
        expect(cloud.docs['shared_wallets/${sharedWallet.id}']!['balance'], 1000000);
      },
    );
  });

  group('Environment Split Bill & Kalkulasi Presisi', () {
    test('bagi rata Rp 100.000 untuk 3 orang tepat jumlahnya tanpa selisih Rp 1', () {
      final now = DateTime(2027, 1, 1, 19);
      final bill = SplitBillModel(
        id: 'sb_eq_1',
        title: 'Makan Malam',
        payerId: 'p1',
        method: SplitBillMethod.equal,
        subtotal: 100000,
        totalAmount: 100000,
        participants: const [
          SplitBillParticipant(id: 'p1', name: 'Avin', isPayer: true, paidAmount: 100000),
          SplitBillParticipant(id: 'p2', name: 'Budi'),
          SplitBillParticipant(id: 'p3', name: 'Citra'),
        ],
        occurredAt: now,
        createdAt: now,
        updatedAt: now,
      );

      final result = SplitBillEngine.calculate(bill);
      expect(result.isBalanced, isTrue);
      final sum = result.shares.fold<double>(0, (s, e) => s + e.netShare);
      expect(sum, 100000);
      expect(result.shares.map((s) => s.netShare), [33334, 33333, 33333]);
      expect(result.transfers, hasLength(2));
      expect(result.transfers.fold<double>(0, (s, t) => s + t.amount), 66666);
    });

    test('Split Bill per item dari hasil OCR struk membagi pajak, service, & diskon secara proporsional', () {
      final receiptItems = const [
        ReceiptLineItem(name: 'Ramen Pedas', quantity: 1, price: 60000),
        ReceiptLineItem(name: 'Sushi Roll', quantity: 1, price: 40000),
        ReceiptLineItem(name: 'Gyoza Sharing', quantity: 1, price: 40000),
      ];
      final draft = SplitBillEngine.fromReceiptItems(
        id: 'sb_ocr_1',
        title: 'Ramen Bareng',
        merchant: 'Ikkudo Ichi',
        receiptItems: receiptItems,
        participants: const [
          SplitBillParticipant(id: 'u1', name: 'Avin'),
          SplitBillParticipant(id: 'u2', name: 'Sinta'),
        ],
        payerId: 'u1',
        taxAmount: 14000,
        serviceChargeAmount: 7000,
        discountAmount: 21000,
      );
      // Assign item: Ramen -> Avin, Sushi -> Sinta, Gyoza -> berdua.
      final assigned = draft.copyWith(
        items: [
          draft.items[0].copyWith(assignedParticipantIds: const ['u1']),
          draft.items[1].copyWith(assignedParticipantIds: const ['u2']),
          draft.items[2].copyWith(assignedParticipantIds: const ['u1', 'u2']),
        ],
      );

      final result = SplitBillEngine.calculate(assigned);
      expect(result.isBalanced, isTrue);
      expect(result.unassignedItems, isEmpty);
      expect(result.grandTotal, 140000);
      // Subtotal Avin = 60k + 20k = 80k; Sinta = 40k + 20k = 60k.
      // Pajak+Service-Diskon = 14k+7k-21k = 0 -> porsi bersih 80k dan 60k.
      final avin = result.shares.firstWhere((s) => s.participantId == 'u1');
      final sinta = result.shares.firstWhere((s) => s.participantId == 'u2');
      expect(avin.netShare, 80000);
      expect(sinta.netShare, 60000);
      expect(result.transfers.single.fromName, 'Sinta');
      expect(result.transfers.single.toName, 'Avin');
      expect(result.transfers.single.amount, 60000);

      final summaryText = SplitBillEngine.formatShareSummary(assigned, result);
      expect(summaryText, contains('Split Bill: Ramen Bareng'));
      expect(summaryText, contains('Sinta -> Avin'));
    });

    test('SplitBillProvider menyimpan offline-first, menandai lunas, & ikut terhapus saat hapus akun', () async {
      final cloud = FakeCloud();
      final phone = await cloud.newPhone();
      final cred = await phone.auth.createUserWithEmailAndPassword(
        email: 'split@contoh.id',
        password: 'rahasia123',
      );
      final uid = cred.user!.uid;

      final splitProvider = SplitBillProvider(
        repository: SplitBillRepository(
          firestore: phone.firestore,
          auth: phone.auth,
        ),
      );
      addTearDown(splitProvider.dispose);

      final now = DateTime.now();
      final bill = SplitBillModel(
        id: 'sb_cloud_1',
        title: 'Nongkrong Kopi',
        payerId: 'me',
        method: SplitBillMethod.equal,
        subtotal: 90000,
        totalAmount: 90000,
        participants: const [
          SplitBillParticipant(id: 'me', name: 'Avin', isPayer: true, paidAmount: 90000),
          SplitBillParticipant(id: 'f1', name: 'Raka'),
        ],
        occurredAt: now,
        createdAt: now,
        updatedAt: now,
      );

      await splitProvider.saveBill(bill);
      expect(splitProvider.openBills, hasLength(1));
      expect(splitProvider.totalReceivableFor('me'), 45000);
      expect(cloud.docs.containsKey('users/$uid/split_bills/sb_cloud_1'), isTrue);

      await splitProvider.markParticipantSettled('sb_cloud_1', 'f1', isSettled: true);
      expect(splitProvider.openBills, isEmpty);
      expect(splitProvider.settledBills, hasLength(1));
      expect(splitProvider.totalReceivableFor('me'), 0);

      // Pastikan deleteAllCloudDataForCurrentUser ikut membersihkan split_bills!
      final financeRepo = FinanceRepository(
        firestore: phone.firestore,
        auth: phone.auth,
      );
      await financeRepo.deleteAllCloudDataForCurrentUser();
      expect(cloud.docs.containsKey('users/$uid/split_bills/sb_cloud_1'), isFalse);
    });
  });

  group('Environment Fitur Premium (Rupopi Pro)', () {
    test('Closed Beta membuka fitur aktif; saat paywall aktif, Free vs Pro terpisah tegas', () {
      const betaEnv = RupopiFeatureEnvironment(
        offlineModeEnabled: true,
        splitBillEnabled: true,
        closedBetaUnlockAll: true,
      );
      expect(
        betaEnv
            .evaluate(RupopiFeature.splitBillItemizedOcr, tier: SubscriptionTier.free)
            .isAllowed,
        isTrue,
      );

      const prodEnv = RupopiFeatureEnvironment(
        offlineModeEnabled: true,
        splitBillEnabled: true,
        closedBetaUnlockAll: false,
      );
      // Fitur inti (mode offline & split bill dasar) tetap gratis!
      expect(
        prodEnv.evaluate(RupopiFeature.offlineMode, tier: SubscriptionTier.free).isAllowed,
        isTrue,
      );
      expect(
        prodEnv.evaluate(RupopiFeature.splitBillBasic, tier: SubscriptionTier.free).isAllowed,
        isTrue,
      );
      // Fitur Pro memerlukan SubscriptionTier.pro.
      final freeItemized = prodEnv.evaluate(
        RupopiFeature.splitBillItemizedOcr,
        tier: SubscriptionTier.free,
      );
      expect(freeItemized.isAllowed, isFalse);
      expect(freeItemized.isProFeature, isTrue);
      expect(freeItemized.upgradePitch, isNotNull);

      expect(
        prodEnv
            .evaluate(RupopiFeature.splitBillItemizedOcr, tier: SubscriptionTier.pro)
            .isAllowed,
        isTrue,
      );

      // Kill-switch environment mematikan fitur bahkan untuk akun Pro.
      const disabledSplitEnv = RupopiFeatureEnvironment(
        splitBillEnabled: false,
        closedBetaUnlockAll: false,
      );
      expect(
        disabledSplitEnv
            .evaluate(RupopiFeature.splitBillItemizedOcr, tier: SubscriptionTier.pro)
            .isAllowed,
        isFalse,
      );
    });
  });
}
