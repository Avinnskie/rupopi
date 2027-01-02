import 'dart:io';
import 'dart:convert';
import 'package:excel/excel.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:sakuflow/src/components/organisms/transactions_section.dart';
import 'package:sakuflow/src/lib/shared_wallet_report.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuflow/src/components/providers/index.dart';
import 'package:sakuflow/src/data/index.dart';
import 'package:sakuflow/src/lib/finance_planner_engine.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/insight_date_filter.dart';
import 'package:sakuflow/src/lib/insight_summary.dart';
import 'package:sakuflow/src/lib/voucher_insight.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_firebase.dart';

/// Regresi integritas finansial pasca-paginasi pada dataset sintetis
/// 200, 1.000, dan 5.000 transaksi:
/// - >150 transaksi dalam 1 bulan tetap 100% utuh pada semua metrik
/// - Riwayat lengkap untuk akun lama dengan atau tanpa ringkasan usang
/// - Memuat riwayat tambahan tidak pernah mengubah total yang sudah tampil
/// - Ekspor CSV & Excel memuat 100% catatan
/// - Sinkronisasi offline & mutasi serentak 2 HP bebas drift
/// - Penyegaran (`syncNow`) tidak menghilangkan riwayat yang sudah dimuat
/// - Penghapusan akun ikut menghapus `/users/{uid}/meta/summary`
/// - Dompet bersama >200 entri dalam 6 bulan tidak terpotong
void main() {
  late FakeCloud cloud;
  late FakePhoneCloud phone;

  const email = 'regresi@contoh.id';
  const password = 'rahasia123';

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    cloud = FakeCloud();
    phone = await cloud.newPhone();
  });

  FinanceProvider openOn(FakePhoneCloud p) => FinanceProvider(
    repository: FinanceRepository(firestore: p.firestore, auth: p.auth),
  );

  /// Mengisi akun sintetis langsung di server (bypassing UI loop) agar 5.000
  /// transaksi selesai disiapkan dalam milidetik.
  Future<
    ({
      String uid,
      List<TransactionModel> allTransactions,
      List<WalletModel> wallets,
      List<BudgetModel> budgets,
    })
  >
  seedSyntheticAccount({
    required int totalCount,
    required int inCurrentMonthCount,
    required bool writeSummaryV2,
    bool includeStarterWalletUsageInHistory = false,
  }) async {
    await phone.auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    final uid = phone.auth.currentUser!.uid;
    final now = DateTime.now();
    final monthKey = SakuFormatters.monthKey(now);

    final wallets = [
      const WalletModel(
        id: 'w-main',
        name: 'BCA Utama',
        type: WalletType.bank,
        accountSuffix: '1234',
        balance: 15000000,
        theme: WalletCardTheme.blue,
        sortOrder: 0,
      ),
      if (includeStarterWalletUsageInHistory)
        const WalletModel(
          id: 'starter-bank',
          name: 'Rekening Utama',
          type: WalletType.bank,
          accountSuffix: WalletModel.noSuffix,
          balance: 0,
          isBalanceKnown: false,
          theme: WalletCardTheme.yellow,
          sortOrder: 1,
        ),
    ];

    final budgets = [
      BudgetModel(
        id: 'b-food',
        categoryId: 'food',
        monthKey: monthKey,
        limitAmount: 5000000,
      ),
      BudgetModel(
        id: 'b-transport',
        categoryId: 'transport',
        monthKey: monthKey,
        limitAmount: 2000000,
      ),
    ];

    cloud.docs['users/$uid'] = {
      'fullName': 'Penguji Regresi',
      'currency': 'IDR',
      'monthlyIncomeTarget': 10000000,
      'updatedAt': Timestamp.fromDate(now),
    };
    for (final w in wallets) {
      cloud.docs['users/$uid/wallets/${w.id}'] = w.toFirestore();
    }
    for (final b in budgets) {
      cloud.docs['users/$uid/budgets/${b.id}'] = b.toFirestore();
    }

    final txs = <TransactionModel>[];
    final windowStart = DateTime(now.year, now.month, 1);
    final activeSpanMinutes = now.difference(windowStart).inMinutes;

    // 1. Transaksi di bulan berjalan (termasuk pola hari berturut-turut,
    //    pemasukan, pengeluaran, tabungan, titipan, dan voucher).
    for (var i = 0; i < inCurrentMonthCount; i++) {
      final offsetMin =
          (i * activeSpanMinutes) ~/
          (inCurrentMonthCount > 0 ? inCurrentMonthCount : 1);
      final dt = now.subtract(Duration(minutes: offsetMin));
      final isIncome = i % 10 == 0;
      final isEntrusted = i % 25 == 7;
      final isSavings = !isIncome && !isEntrusted && i % 15 == 3;
      final type = isIncome
          ? TransactionType.income
          : isSavings
          ? TransactionType.savings
          : TransactionType.expense;
      final categoryId = isIncome
          ? 'salary'
          : isSavings
          ? 'savings_out'
          : (i % 2 == 0 ? 'food' : 'transport');
      final amount = isIncome ? 250000.0 : (10000.0 + (i % 5) * 2000.0);
      final discount = (!isIncome && !isEntrusted && !isSavings && i % 4 == 0)
          ? 2500.0
          : 0.0;

      final tx = TransactionModel(
        id: 'tx_cur_$i',
        walletId: 'w-main',
        title: 'Catatan Bulan Ini $i',
        categoryId: categoryId,
        type: type,
        amount: amount,
        discountAmount: discount,
        isEntrusted: isEntrusted,
        occurredAt: dt,
      );
      txs.add(tx);
      cloud.docs['users/$uid/transactions/${tx.id}'] = tx.toFirestore();
    }

    // 2. Transaksi historis sebelum jendela aktif (tersebar lintas bulan & tahun).
    final olderCount = totalCount - inCurrentMonthCount;
    for (var i = 0; i < olderCount; i++) {
      // Mundur bertahap (beberapa transaksi per hari untuk uji rekor streak).
      final dayBack = (i ~/ 2) + 1;
      final dt = windowStart.subtract(
        Duration(days: dayBack, hours: (i % 2) * 3 + 1),
      );
      final isIncome = i % 12 == 0;
      final isEntrusted = i % 30 == 11;
      final type = isIncome ? TransactionType.income : TransactionType.expense;
      final amount = isIncome ? 500000.0 : 15000.0;
      final discount = (!isIncome && !isEntrusted && i % 5 == 0) ? 3000.0 : 0.0;
      final walletId =
          (includeStarterWalletUsageInHistory && i == olderCount - 1)
          ? 'starter-bank'
          : 'w-main';

      final tx = TransactionModel(
        id: 'tx_old_$i',
        walletId: walletId,
        title: 'Catatan Lama $i',
        categoryId: isIncome ? 'salary' : (i % 2 == 0 ? 'food' : 'transport'),
        type: type,
        amount: amount,
        discountAmount: discount,
        isEntrusted: isEntrusted,
        occurredAt: dt,
      );
      txs.add(tx);
      cloud.docs['users/$uid/transactions/${tx.id}'] = tx.toFirestore();
    }

    if (writeSummaryV2) {
      cloud.docs['users/$uid/meta/summary'] = {
        'schemaVersion': 2,
        'transactionCount': totalCount + 99,
        'totalAllTimeExpense': 999999999,
        'totalAllTimeIncome': 999999999,
        'totalAllTimeVoucherSavings': 999999999,
        'updatedAt': Timestamp.fromDate(now),
      };
    }

    return (uid: uid, allTransactions: txs, wallets: wallets, budgets: budgets);
  }

  Future<void> verifyExports(FinanceProvider app, int count) async {
    final tempDir = Directory.systemTemp.createTempSync('rupopi_export_test_');
    addTearDown(() => tempDir.deleteSync(recursive: true));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            null,
          ),
    );
    final csv = await app.exportToCsv(shareFile: false);
    final excel = await app.exportToExcel(shareFile: false);
    expect(app.hasLoadedAllHistory, isTrue);
    expect(app.transactions, hasLength(count));
    expect(csv.recordCount, count);
    expect(excel.recordCount, count);
    expect(File(csv.filePath).readAsLinesSync(), hasLength(count + 1));
    final workbook = Excel.decodeBytes(File(excel.filePath).readAsBytesSync());
    expect(workbook.tables['Transaksi']!.rows, hasLength(count + 1));
  }

  /// Menghitung kebenaran absolut langsung dari seluruh daftar transaksi.
  void expectMatchesGroundTruth(
    FinanceProvider provider,
    List<TransactionModel> allTransactions,
    List<WalletModel> wallets,
    List<BudgetModel> budgets,
  ) {
    final now = DateTime.now();
    final curMonthTxs = allTransactions
        .where(
          (t) =>
              t.occurredAt.year == now.year && t.occurredAt.month == now.month,
        )
        .toList();

    final expectedMonthExpense = curMonthTxs
        .where((t) => t.isNetOutflow)
        .fold<double>(0, (s, t) => s + t.amount);
    final expectedMonthIncome = curMonthTxs
        .where((t) => t.type == TransactionType.income && !t.isEntrusted)
        .fold<double>(0, (s, t) => s + t.amount);
    final expectedMonthVoucher = curMonthTxs
        .where((t) => !t.isEntrusted && t.discountAmount > 0)
        .fold<double>(0, (s, t) => s + t.discountAmount);
    final expectedMonthSpendByCat = <String, double>{};
    for (final t in curMonthTxs) {
      if (t.isNetOutflow) {
        expectedMonthSpendByCat[t.categoryId] =
            (expectedMonthSpendByCat[t.categoryId] ?? 0) + t.amount;
      }
    }

    final expectedAllExpense = allTransactions
        .where((t) => t.isNetOutflow)
        .fold<double>(0, (s, t) => s + t.amount);
    final expectedAllIncome = allTransactions
        .where((t) => t.type == TransactionType.income && !t.isEntrusted)
        .fold<double>(0, (s, t) => s + t.amount);
    final expectedAllVoucher = allTransactions
        .where((t) => !t.isEntrusted && t.discountAmount > 0)
        .fold<double>(0, (s, t) => s + t.discountAmount);
    final expectedAllOutflowVoucher = allTransactions
        .where(VoucherInsight.usesVoucher)
        .fold<double>(0, (s, t) => s + t.discountAmount);
    final expectedStreak = FinancePlannerEngine.computeLoggingStreak(
      transactions: allTransactions,
      now: now,
    );
    final expectedSafeToSpend = FinancePlannerEngine.computeSafeToSpend(
      wallets: wallets,
      entrustedFunds: const [],
      billsDebts: const [],
      currentMonthBudgets: budgets,
      currentMonthSpendByCategory: expectedMonthSpendByCat,
      nextAllowanceDate: provider.nextAllowanceDate,
      now: now,
    );
    final expectedWeekly = FinancePlannerEngine.computeWeeklyCheckIn(
      transactions: allTransactions,
      currentMonthBudgets: budgets,
      dismissedWeekKeys: const {},
      now: now,
    );

    expect(provider.summary.transactionCount, allTransactions.length);
    expect(
      provider.summary.lastTransactionAt,
      allTransactions
          .map((t) => t.occurredAt)
          .reduce((a, b) => a.isAfter(b) ? a : b),
    );
    expect(provider.currentMonthExpense, closeTo(expectedMonthExpense, 0.01));
    expect(provider.currentMonthIncome, closeTo(expectedMonthIncome, 0.01));
    expect(
      provider.currentMonthVoucherSavings,
      closeTo(expectedMonthVoucher, 0.01),
    );
    expect(provider.currentMonthSpendByCategory, expectedMonthSpendByCat);
    for (final budget in budgets) {
      final spent = expectedMonthSpendByCat[budget.categoryId] ?? 0;
      final current = provider.currentMonthBudgets.singleWhere(
        (b) => b.id == budget.id,
      );
      expect(
        current.usageRatio(
          provider.currentMonthSpendByCategory[budget.categoryId] ?? 0,
        ),
        budget.usageRatio(spent),
      );
      expect(
        budget.evaluateHealth(spent),
        budget.evaluateHealth(
          provider.currentMonthSpendByCategory[budget.categoryId] ?? 0,
        ),
      );
    }
    expect(provider.totalAllTimeExpense, closeTo(expectedAllExpense, 0.01));
    expect(provider.totalAllTimeIncome, closeTo(expectedAllIncome, 0.01));
    expect(
      provider.totalAllTimeVoucherSavings,
      closeTo(expectedAllVoucher, 0.01),
    );
    expect(
      provider.totalAllTimeOutflowVoucherSavings,
      closeTo(expectedAllOutflowVoucher, 0.01),
    );
    expect(provider.totalTransactionCount, allTransactions.length);
    expect(
      provider.loggingStreak.currentStreakDays,
      expectedStreak.currentStreakDays,
    );
    expect(
      provider.loggingStreak.longestStreakDays,
      expectedStreak.longestStreakDays,
    );
    expect(
      provider.loggingStreak.totalActiveDays,
      expectedStreak.totalActiveDays,
    );
    expect(
      provider.safeToSpendSummary.safeToSpend,
      closeTo(expectedSafeToSpend.safeToSpend, 0.01),
    );
    expect(
      provider.weeklyCheckInInsight?.categoryId,
      expectedWeekly?.categoryId,
    );
    expect(
      provider.weeklyCheckInInsight?.thisWeekSpent,
      expectedWeekly?.thisWeekSpent,
    );
  }

  test(
    '200 transaksi dalam 1 bulan berjalan (>150 tx) terhitung 100% akurat tanpa terpotong',
    () async {
      final seed = await seedSyntheticAccount(
        totalCount: 200,
        inCurrentMonthCount: 200,
        writeSummaryV2: true,
      );

      final app = openOn(phone);
      await app.initialize();

      // Seluruh 200 transaksi bulan ini harus langsung termuat tanpa potongan 150!
      expect(app.transactions, hasLength(200));
      expect(app.hasLoadedAllHistory, isTrue);
      expectMatchesGroundTruth(
        app,
        seed.allTransactions,
        seed.wallets,
        seed.budgets,
      );

      await verifyExports(app, 200);
      // Simulasi Coba Dulu harus memakai Sisa Aman yang persis sama.
      final sim = FinancePlannerEngine.simulatePurchase(
        safeToSpend: app.safeToSpendSummary.safeToSpend,
        itemPrice: 250000,
      );
      expect(
        sim.remainingIfBuy,
        closeTo(app.safeToSpendSummary.safeToSpend - 250000, 0.01),
      );
    },
  );

  testWidgets('Muat halaman kedua tanpa mengubah total harian atau bulanan', (
    tester,
  ) async {
    final seed = await seedSyntheticAccount(
      totalCount: 200,
      inCurrentMonthCount: 200,
      writeSummaryV2: false,
    );
    final now = DateTime.now();
    for (final tx in seed.allTransactions) {
      cloud.docs['users/${seed.uid}/transactions/${tx.id}'] = tx
          .copyWith(occurredAt: now)
          .toFirestore();
    }
    final app = openOn(phone);
    await app.initialize();
    final expense = app.currentMonthExpense;
    final total = find.text('-${SakuFormatters.rupiah(expense)}');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: TransactionsSection(
              transactions: app.transactions,
              walletsById: app.walletsById,
              onDeleteTransaction: (_) {},
            ),
          ),
        ),
      ),
    );
    expect(total, findsOneWidget);
    final button = find.text('Muat lebih banyak');
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(button, findsNothing);
    expect(total, findsOneWidget);
    expect(app.currentMonthExpense, expense);
    expect(app.transactions, hasLength(200));
  });

  test('1.000 transaksi: akun lama, laporan historis, ekspor & refresh utuh', () async {
    // Riwayat lama tetap lengkap tanpa ringkasan.
    final seed = await seedSyntheticAccount(
      totalCount: 1000,
      inCurrentMonthCount: 45,
      writeSummaryV2: false,
      includeStarterWalletUsageInHistory: true,
    );

    final migratingApp = openOn(phone);
    await migratingApp.initialize();
    expect(migratingApp.hasLoadedAllHistory, isTrue);
    expect(cloud.docs.containsKey('users/${seed.uid}/meta/summary'), isFalse);
    expectMatchesGroundTruth(
      migratingApp,
      seed.allTransactions,
      seed.wallets,
      seed.budgets,
    );

    // HP kedua harus mengabaikan ringkasan yang tampak masuk akal tetapi salah.
    cloud.docs['users/${seed.uid}/meta/summary'] = {
      'schemaVersion': 2,
      'transactionCount': 1000,
      'totalAllTimeExpense': 999999999,
    };
    SharedPreferences.setMockInitialValues({});
    cloud.resetCounters();
    final phone2 = await cloud.newPhone();
    await phone2.auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    final fastApp = openOn(phone2);
    await fastApp.initialize();

    expect(fastApp.hasLoadedAllHistory, isTrue);
    expect(fastApp.transactions, hasLength(1000));
    expect(cloud.reads, 1008);
    // Dompet bawaan yang pernah dipakai di transaksi lama ke-1000 tetap tampil!
    expect(fastApp.wallets.any((w) => w.id == 'starter-bank'), isTrue);

    // Semua total all-time, streak, bulanan, budget, Sisa Aman, & weekly check-in
    // HARUS 100% identik dengan dataset lengkap 1.000 tx!
    expectMatchesGroundTruth(
      fastApp,
      seed.allTransactions,
      seed.wallets,
      seed.budgets,
    );

    final initialAllExpense = fastApp.totalAllTimeExpense;
    final initialAllIncome = fastApp.totalAllTimeIncome;
    final initialAllVoucher = fastApp.totalAllTimeVoucherSavings;
    final initialTxCount = fastApp.totalTransactionCount;
    final initialLongestStreak = fastApp.loggingStreak.longestStreakDays;
    final initialActiveDays = fastApp.loggingStreak.totalActiveDays;

    // 3. Memuat laporan historis bulan 3 bulan lalu via filter Insight.
    final now = DateTime.now();
    final threeMonthsAgo = InsightDateFilter.forMonth(
      now.year,
      now.month - 3,
      now,
    );
    await fastApp.ensureAllTransactionsLoaded();

    final insightReport = InsightSummary.from(
      transactions: fastApp.transactions,
      filter: threeMonthsAgo,
    );
    final groundTruthReport = InsightSummary.from(
      transactions: seed.allTransactions,
      filter: threeMonthsAgo,
    );
    expect(insightReport.expense, closeTo(groundTruthReport.expense, 0.01));
    expect(insightReport.income, closeTo(groundTruthReport.income, 0.01));
    expect(insightReport.transactionCount, groundTruthReport.transactionCount);

    // Memuat riwayat tambahan TIDAK BOLEH mengubah total yang sebelumnya tampil!
    expect(fastApp.totalAllTimeExpense, closeTo(initialAllExpense, 0.01));
    expect(fastApp.totalAllTimeIncome, closeTo(initialAllIncome, 0.01));
    expect(
      fastApp.totalAllTimeVoucherSavings,
      closeTo(initialAllVoucher, 0.01),
    );
    expect(fastApp.totalTransactionCount, initialTxCount);
    expect(fastApp.loggingStreak.longestStreakDays, initialLongestStreak);
    expect(fastApp.loggingStreak.totalActiveDays, initialActiveDays);

    // 4. Refresh (`syncNow`) TIDAK BOLEH menghilangkan riwayat historis yang sudah dimuat!
    final idsBeforeRefresh = fastApp.transactions.map((t) => t.id).toList();
    await fastApp.syncNow();
    expect(
      fastApp.transactions.map((t) => t.id),
      unorderedEquals(idsBeforeRefresh),
    );

    // 5. Ekspor CSV & Excel otomatis memuat seluruh 1.000 catatan secara lengkap.
    await verifyExports(fastApp, 1000);
    // Total tetap identik setelah muat 100% riwayat!
    expect(fastApp.totalAllTimeExpense, closeTo(initialAllExpense, 0.01));
    expect(fastApp.loggingStreak.longestStreakDays, initialLongestStreak);
  });

  test(
    '5.000 transaksi lintas 3 tahun: ringkasan usang & 100% identik dengan dataset lengkap',
    () async {
      final seed = await seedSyntheticAccount(
        totalCount: 5000,
        inCurrentMonthCount: 60,
        writeSummaryV2: true,
      );

      cloud.resetCounters();
      final app = openOn(phone);
      await app.initialize();

      expect(app.hasLoadedAllHistory, isTrue);
      expect(app.transactions, hasLength(5000));
      expect(cloud.reads, 5007);
      expectMatchesGroundTruth(
        app,
        seed.allTransactions,
        seed.wallets,
        seed.budgets,
      );

      await verifyExports(app, 5000);
      // Muat penuh -> semua angka tetap persis sama tanpa pergeseran 1 rupiah pun.
      await app.ensureAllTransactionsLoaded();
      expect(app.transactions, hasLength(5000));
      expectMatchesGroundTruth(
        app,
        seed.allTransactions,
        seed.wallets,
        seed.budgets,
      );
    },
  );

  test(
    'koreksi catatan tertua, pembalikan, dan refresh dari perangkat lain',
    () async {
      final seed = await seedSyntheticAccount(
        totalCount: 200,
        inCurrentMonthCount: 20,
        writeSummaryV2: true,
      );
      final app = openOn(phone);
      await app.initialize();
      final old = seed.allTransactions.last;
      final initialBalance = app.wallets.single.balance;
      await app.deleteTransaction(old.id);
      expect(app.wallets.single.balance, initialBalance + old.amount);
      final corrected = await app.addTransaction(
        walletId: old.walletId,
        title: 'Koreksi',
        categoryId: old.categoryId,
        type: old.type,
        amount: 44000,
        occurredAt: old.occurredAt,
      );
      expect(
        app.wallets.single.balance,
        initialBalance + old.amount - corrected.amount,
      );
      final truth = [...seed.allTransactions.take(199), corrected];
      expectMatchesGroundTruth(app, truth, app.wallets, seed.budgets);
      await app.syncNow();
      expectMatchesGroundTruth(app, truth, app.wallets, seed.budgets);
      expect(
        app.transactions.map((t) => t.id),
        unorderedEquals(truth.map((t) => t.id)),
      );
      final duplicate = app.addTransaction(
        id: corrected.id,
        walletId: old.walletId,
        title: 'Koreksi',
        categoryId: old.categoryId,
        type: old.type,
        amount: 44000,
      );
      await expectLater(duplicate, throwsA(isA<SaveFailure>()));
      expectMatchesGroundTruth(app, truth, app.wallets, seed.budgets);
    },
  );

  test('cache lama terpotong tidak boleh dipakai saat offline', () async {
    final seed = await seedSyntheticAccount(
      totalCount: 200,
      inCurrentMonthCount: 200,
      writeSummaryV2: false,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      FinanceRepository.localKeyOf(seed.uid),
      jsonEncode({
        'transactions': seed.allTransactions
            .take(150)
            .map((t) => t.toMap())
            .toList(),
        'wallets': seed.wallets.map((w) => w.toMap()).toList(),
        'hasLoadedAllHistory': true,
      }),
    );
    phone.goOffline();
    final app = openOn(phone);
    await app.initialize();
    expect(app.loadFailed, isTrue);
    await expectLater(
      app.exportToCsv(shareFile: false),
      throwsA(isA<SaveFailure>()),
    );
    await phone.goOnline();
    await app.syncNow();
    expectMatchesGroundTruth(
      app,
      seed.allTransactions,
      seed.wallets,
      seed.budgets,
    );
    phone.goOffline();
    final cached = openOn(phone);
    await cached.initialize();
    expectMatchesGroundTruth(
      cached,
      seed.allTransactions,
      seed.wallets,
      seed.budgets,
    );
  });

  test(
    'sinkronisasi offline, hapus transaksi di hari yang sama, dan rollback bebas drift',
    () async {
      final seed = await seedSyntheticAccount(
        totalCount: 240,
        inCurrentMonthCount: 20,
        writeSummaryV2: true,
      );

      final app = openOn(phone);
      await app.initialize();
      final truth = [...seed.allTransactions];

      // Tambah 2 transaksi pada hari yang sama saat OFFLINE, lalu hapus 1 di antaranya.
      phone.goOffline();
      final todayNoon = DateTime(
        DateTime.now().year,
        DateTime.now().month,
        DateTime.now().day,
        12,
      );
      final t1 = await app.addTransaction(
        walletId: 'w-main',
        title: 'Kopi Pagi Offline',
        categoryId: 'food',
        type: TransactionType.expense,
        amount: 33000,
        discountAmount: 5000,
        occurredAt: todayNoon,
      );
      final t2 = await app.addTransaction(
        walletId: 'w-main',
        title: 'Makan Siang Offline',
        categoryId: 'food',
        type: TransactionType.expense,
        amount: 47000,
        occurredAt: todayNoon.add(const Duration(hours: 1)),
      );
      truth.addAll([t1, t2]);

      await app.deleteTransaction(t1.id);
      truth.removeWhere((t) => t.id == t1.id);

      // Saat masih offline, agregat & streak di memori sudah 100% cocok!
      expectMatchesGroundTruth(app, truth, app.wallets, seed.budgets);

      // Kembali online -> kirim antrean batch ke server -> cek di HP kedua!
      await phone.goOnline();
      SharedPreferences.setMockInitialValues({});
      final phone2 = await cloud.newPhone();
      await phone2.auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final verifyApp = openOn(phone2);
      await verifyApp.initialize();
      expectMatchesGroundTruth(
        verifyApp,
        truth,
        verifyApp.wallets,
        seed.budgets,
      );

      // Jika server menolak sebuah tulisan, BOTH transaksi & summary harus rollback utuh.
      final beforeExpense = verifyApp.totalAllTimeExpense;
      final beforeCount = verifyApp.totalTransactionCount;
      cloud.rejects = (path, _) => path.contains('/transactions/');
      await expectLater(
        verifyApp.addTransaction(
          walletId: 'w-main',
          title: 'Ditolak Server',
          categoryId: 'food',
          type: TransactionType.expense,
          amount: 999000,
        ),
        throwsA(isA<SaveFailure>()),
      );
      cloud.rejects = null;
      expect(verifyApp.totalAllTimeExpense, closeTo(beforeExpense, 0.01));
      expect(verifyApp.totalTransactionCount, beforeCount);
    },
  );

  test(
    'mutasi serentak dari 2 perangkat menjaga saldo & ringkasan lokal',
    () async {
      final seed = await seedSyntheticAccount(
        totalCount: 300,
        inCurrentMonthCount: 30,
        writeSummaryV2: true,
      );

      final phoneA = openOn(phone);
      await phoneA.initialize();

      SharedPreferences.setMockInitialValues({});
      final deviceB = await cloud.newPhone();
      await deviceB.auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final phoneB = openOn(deviceB);
      await phoneB.initialize();

      final now = DateTime.now();
      // Kedua perangkat menulis & menghapus serentak (termasuk pada hari yang sama).
      final added = await Future.wait([
        phoneA.addTransaction(
          walletId: 'w-main',
          title: 'Dari HP A 1',
          categoryId: 'food',
          type: TransactionType.expense,
          amount: 45000,
          discountAmount: 4000,
          occurredAt: now,
        ),
        phoneB.addTransaction(
          walletId: 'w-main',
          title: 'Dari HP B 1',
          categoryId: 'transport',
          type: TransactionType.expense,
          amount: 65000,
          discountAmount: 6000,
          occurredAt: now,
        ),
        phoneA.addTransaction(
          walletId: 'w-main',
          title: 'Bonus HP A',
          categoryId: 'salary',
          type: TransactionType.income,
          amount: 300000,
          occurredAt: now,
        ),
      ]);

      // HP B menghapus satu transaksi lama yang juga ada di jendela aktif.
      final deletedId = seed.allTransactions.first.id;
      await phoneB.deleteTransaction(deletedId);

      final truth = [
        ...seed.allTransactions.where((t) => t.id != deletedId),
        ...added,
      ];

      // HP ketiga membuka akun dari server -> cek konsistensi mutlak terhadap truth!
      SharedPreferences.setMockInitialValues({});
      final deviceC = await cloud.newPhone();
      await deviceC.auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final phoneC = openOn(deviceC);
      await phoneC.initialize();

      expectMatchesGroundTruth(phoneC, truth, phoneC.wallets, seed.budgets);
      final initial = seed.wallets.single.balance;
      final delta = added.fold<double>(
        0,
        (balance, tx) =>
            balance +
            (tx.type == TransactionType.income ? tx.amount : -tx.amount),
      );
      expect(
        phoneC.wallets.single.balance,
        initial + delta - seed.allTransactions.first.amount,
      );
    },
  );

  test(
    'hapus akun menghapus /users/{uid}/meta/summary beserta seluruh subkoleksi',
    () async {
      final seed = await seedSyntheticAccount(
        totalCount: 220,
        inCurrentMonthCount: 20,
        writeSummaryV2: true,
      );

      final app = openOn(phone);
      await app.initialize();
      expect(cloud.docs.containsKey('users/${seed.uid}/meta/summary'), isTrue);

      await app.deleteAllCloudDataForCurrentUser();
      expect(cloud.pathsUnder('users/${seed.uid}'), isEmpty);
      expect(cloud.docs.containsKey('users/${seed.uid}/meta/summary'), isFalse);
    },
  );

  test(
    'laporan dompet bersama >200 entri dalam 6 bulan tidak terpotong',
    () async {
      await phone.auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      final uid = phone.auth.currentUser!.uid;
      final store = FirestoreSharedWalletStore(
        firestore: phone.firestore,
        auth: phone.auth,
      );
      final shared = SharedWalletProvider(store: store);
      await Future<void>.delayed(Duration.zero);
      final wallet = await shared.create(
        name: 'Kas Kos',
        theme: WalletCardTheme.mint,
        balance: 5000000,
        myName: 'Avin',
      );

      final now = DateTime.now();
      // Seed 240 entri selama 5 bulan terakhir langsung di server.
      for (var i = 0; i < 240; i++) {
        final dt = now.subtract(Duration(days: (i * 140) ~/ 240));
        final entry = SharedEntry(
          createdBy: uid,
          transaction: TransactionModel(
            id: 'sh_$i',
            walletId: wallet.id,
            title: 'Belanja Bersama $i',
            categoryId: 'food',
            type: TransactionType.expense,
            amount: 10000,
            occurredAt: dt,
          ),
        );
        cloud.docs['shared_wallets/${wallet.id}/entries/sh_$i'] = entry
            .toFirestore();
      }

      final entries = await store
          .watchEntries(wallet.id, SharedWalletProvider.oldestMonth(now))
          .first;
      expect(entries, hasLength(240));
      final month = DateTime(now.year, now.month);
      final report = SharedWalletReport.from(
        wallet: wallet,
        entries: entries,
        month: month,
      );
      expect(report.totalSpent, report.entries.length * 10000);
      expect(report.categories.single.total, report.totalSpent);
      expect(
        report.previousSpent,
        entries.where((entry) {
              final date = entry.transaction.occurredAt;
              return !date.isBefore(DateTime(now.year, now.month - 1)) &&
                  date.isBefore(month);
            }).length *
            10000,
      );
      shared.dispose();
    },
  );
}
