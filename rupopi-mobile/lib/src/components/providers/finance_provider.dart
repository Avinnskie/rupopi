import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../data/index.dart';
import 'package:sakuflow/src/lib/index.dart';
import 'package:sakuflow/src/lib/payday.dart';
import 'package:sakuflow/src/lib/receipt_header_reader.dart';
import 'package:sakuflow/src/lib/voice_transaction_parser.dart';

import 'shared_wallet_provider.dart';

class FinanceAlert {
  const FinanceAlert({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.isCritical,
  });

  final String id;
  final String title;
  final String subtitle;
  final bool isCritical;
}

class ScannerPrefillDraft {
  const ScannerPrefillDraft({
    required this.title,
    required this.categoryId,
    this.expectedPrice,
    this.plannedPurchaseId,
  });

  final String title;
  final String categoryId;
  final double? expectedPrice;
  final String? plannedPurchaseId;
}

class FinanceProvider extends ChangeNotifier {
  FinanceProvider({FinanceRepository? repository, SharedWalletProvider? shared})
      : _shared = shared,
        _repository = repository ??
            FinanceRepository(
              firestore: FirebaseBootstrap.firestoreOrNull,
              auth: FirebaseBootstrap.authOrNull,
            ) {
    shared?.addListener(notifyListeners);
  }

  final FinanceRepository _repository;

  /// Dompet bersama. Ikut muncul di pilihan dompet, tetapi saldo dan
  /// catatannya tidak pernah masuk hitungan pribadi.
  final SharedWalletProvider? _shared;

  @override
  void dispose() {
    _shared?.removeListener(notifyListeners);
    super.dispose();
  }

  final Uuid _uuid = const Uuid();

  static const _hiddenWalletsPrefKey = 'sakuflow_hidden_wallet_ids_v1';
  static const _hideTotalWalletPrefKey = 'sakuflow_hide_total_wallet_balance_v1';
  static const _nextAllowancePrefKey = 'rupopi_next_allowance_date_v1';
  static const _allowanceCycleDayPrefKey = 'rupopi_allowance_cycle_day_v1';
  static const _dismissedCheckInsPrefKey = 'rupopi_dismissed_checkins_v1';

  List<WalletModel> _wallets = [];
  List<TransactionModel> _transactions = [];
  List<SavingsGoalModel> _savingsGoals = [];
  List<BudgetModel> _budgets = [];
  List<BillDebtModel> _billsDebts = [];
  List<EntrustedFundModel> _entrustedFunds = [];
  List<PlannedPurchaseModel> _plannedPurchases = [];
  Set<String> _hiddenWalletIds = <String>{};
  bool _hideTotalWalletBalance = false;
  DateTime _nextAllowanceDate = _defaultNextAllowanceDate();

  /// Tanggal gajian rutin dari profil. Kosong kalau belum pernah diatur.
  int? _allowanceCycleDay;
  bool _hasSavedAllowanceDate = false;
  Set<String> _dismissedCheckInWeeks = <String>{};
  ScannerPrefillDraft? _pendingScannerDraft;

  static DateTime _defaultNextAllowanceDate() {
    final now = DateTime.now();
    // Default cycle: 1st of next month (or +10 days if very close to month end)
    final firstNextMonth = DateTime(now.year, now.month + 1, 1);
    if (firstNextMonth.difference(now).inDays < 4) {
      return DateTime(now.year, now.month, now.day).add(const Duration(days: 14));
    }
    return firstNextMonth;
  }

  bool _isLoading = true;
  bool _isSyncing = false;
  String? _lastError;

  bool get isLoading => _isLoading;
  bool get isSyncing => _isSyncing;
  String? get lastError => _lastError;
  bool get isCloudSyncActive => _repository.isCloudSyncActive;
  DateTime get nextAllowanceDate => _nextAllowanceDate;
  ScannerPrefillDraft? get pendingScannerDraft => _pendingScannerDraft;

  Set<String> get hiddenWalletIds => Set.unmodifiable(_hiddenWalletIds);
  bool isWalletBalanceHidden(String walletId) =>
      _hiddenWalletIds.contains(walletId);
  bool get areAllWalletBalancesHidden =>
      _wallets.isNotEmpty &&
      _wallets.every((w) => _hiddenWalletIds.contains(w.id));
  bool get isTotalWalletBalanceHidden =>
      _hideTotalWalletBalance || areAllWalletBalancesHidden;

  List<WalletModel> get wallets => List.unmodifiable(_wallets);

  /// Dompet yang bisa dipilih saat mencatat: milik sendiri, lalu yang bersama.
  List<WalletModel> get recordWallets => List.unmodifiable([
        ..._wallets,
        ...?_shared?.wallets.map((w) => w.toWallet()),
      ]);

  List<WalletModel> get activeWallets =>
      _wallets.where((w) => w.isActive).toList(growable: false);
  List<TransactionModel> get transactions => List.unmodifiable(_transactions);

  /// Toko yang pernah dicatat, paling sering lebih dulu lalu yang terbaru.
  /// Nama yang baru saja kamu betulkan jadi menang atas salah baca lamanya.
  List<KnownMerchant> get knownMerchants {
    final counts = <String, int>{};
    final latest = <String, TransactionModel>{};
    for (final t in _transactions) {
      final name = t.merchant?.trim() ?? '';
      if (t.type != TransactionType.expense ||
          name.length < 4 ||
          name == 'Struk Belanja') {
        continue;
      }
      final key = name.toLowerCase();
      counts[key] = (counts[key] ?? 0) + 1;
      final known = latest[key];
      if (known == null || t.occurredAt.isAfter(known.occurredAt)) {
        latest[key] = t;
      }
    }
    final keys = latest.keys.toList()
      ..sort((a, b) {
        final byCount = counts[b]!.compareTo(counts[a]!);
        return byCount != 0
            ? byCount
            : latest[b]!.occurredAt.compareTo(latest[a]!.occurredAt);
      });
    return [
      for (final key in keys.take(200))
        (
          name: latest[key]!.merchant!.trim(),
          categoryId: latest[key]!.categoryId,
        ),
    ];
  }

  /// Nama yang pernah dicatat beserta kategori terakhirnya, yang terbaru lebih
  /// dulu. Catat Suara memakainya untuk mengenali nama yang salah dengar dan
  /// mengikuti kategori yang kamu betulkan.
  List<SpokenHabit> get spokenHabits {
    final habits = <String, SpokenHabit>{};
    for (final t in _transactions) {
      if (habits.length >= 200) break;
      final isIncome = t.type == TransactionType.income;
      if (!isIncome && t.type != TransactionType.expense) continue;
      for (final name in {t.title.trim(), t.merchant?.trim() ?? ''}) {
        if (name.length < 3 || name.length > 40 || name == 'Struk Belanja') {
          continue;
        }
        if (CategoryCatalog.all.any((c) => c.label == name)) continue;
        habits.putIfAbsent(
          '$isIncome ${name.toLowerCase()}',
          () => (title: name, categoryId: t.categoryId, isIncome: isIncome),
        );
      }
    }
    return habits.values.toList(growable: false);
  }

  List<SavingsGoalModel> get savingsGoals => List.unmodifiable(_savingsGoals);
  List<BudgetModel> get budgets => List.unmodifiable(_budgets);
  List<BillDebtModel> get billsDebts => List.unmodifiable(_billsDebts);
  List<EntrustedFundModel> get entrustedFunds =>
      List.unmodifiable(_entrustedFunds);
  List<EntrustedFundModel> get activeEntrustedFunds =>
      _entrustedFunds.where((f) => !f.isSettled).toList(growable: false);
  List<PlannedPurchaseModel> get plannedPurchases =>
      List.unmodifiable(_plannedPurchases);
  List<PlannedPurchaseModel> get activePlannedPurchases => _plannedPurchases
      .where((p) => p.status == PlannedPurchaseStatus.saved)
      .toList(growable: false);

  Map<String, WalletModel> get walletsById => {
        for (final w in recordWallets) w.id: w,
      };

  double get totalBalance =>
      _wallets.where((w) => w.isActive).fold(0.0, (sum, w) => sum + w.balance);

  double get totalEntrustedHeld {
    final activeIds = _wallets.where((w) => w.isActive).map((w) => w.id).toSet();
    return _entrustedFunds
        .where((f) => !f.isSettled && activeIds.contains(f.walletId))
        .fold(0.0, (sum, f) => sum + f.remainingAmount);
  }

  double get totalPersonalBalance => totalBalance - totalEntrustedHeld;

  double entrustedAmountForWallet(String walletId) => _entrustedFunds
      .where((f) => !f.isSettled && f.walletId == walletId)
      .fold(0.0, (sum, f) => sum + f.remainingAmount);

  double personalBalanceForWallet(String walletId) {
    final wallet = walletsById[walletId];
    if (wallet == null) return 0;
    return wallet.balance - entrustedAmountForWallet(walletId);
  }

  double get currentMonthVoucherSavings => currentMonthTransactions
      .where((t) => !t.isEntrusted && t.discountAmount > 0)
      .fold(0.0, (sum, t) => sum + t.discountAmount);

  double get totalAllTimeVoucherSavings => _transactions
      .where((t) => !t.isEntrusted && t.discountAmount > 0)
      .fold(0.0, (sum, t) => sum + t.discountAmount);

  int get currentMonthVoucherCount => currentMonthTransactions
      .where((t) => !t.isEntrusted && t.discountAmount > 0)
      .length;

  SafeToSpendSummary get safeToSpendSummary =>
      FinancePlannerEngine.computeSafeToSpend(
        wallets: _wallets,
        entrustedFunds: _entrustedFunds,
        billsDebts: _billsDebts,
        currentMonthBudgets: currentMonthBudgets,
        currentMonthSpendByCategory: currentMonthSpendByCategory,
        nextAllowanceDate: _nextAllowanceDate,
      );

  WeeklyCheckInInsight? get weeklyCheckInInsight =>
      FinancePlannerEngine.computeWeeklyCheckIn(
        transactions: _transactions,
        currentMonthBudgets: currentMonthBudgets,
        dismissedWeekKeys: _dismissedCheckInWeeks,
      );

  LoggingStreakSummary get loggingStreak =>
      FinancePlannerEngine.computeLoggingStreak(
        transactions: _transactions,
      );

  double get totalSavingsCollected =>
      _savingsGoals.fold(0.0, (sum, g) => sum + g.currentAmount);

  double get totalSavingsTarget =>
      _savingsGoals.fold(0.0, (sum, g) => sum + g.targetAmount);

  String get currentMonthKey => SakuFormatters.monthKey(DateTime.now());

  List<TransactionModel> get currentMonthTransactions {
    final now = DateTime.now();
    return _transactions
        .where((t) =>
            t.occurredAt.year == now.year && t.occurredAt.month == now.month)
        .toList();
  }

  double get currentMonthExpense => currentMonthTransactions
      .where((t) => t.isNetOutflow)
      .fold(0.0, (sum, t) => sum + t.amount);

  double get totalAllTimeExpense => _transactions
      .where((t) => t.isNetOutflow)
      .fold(0.0, (sum, t) => sum + t.amount);

  double get currentMonthIncome => currentMonthTransactions
      .where((t) => t.type == TransactionType.income && !t.isEntrusted)
      .fold(0.0, (sum, t) => sum + t.amount);

  double get currentMonthSavingsFlow => currentMonthTransactions
      .where((t) => t.type == TransactionType.savings)
      .fold(0.0, (sum, t) => sum + t.amount);

  double get monthlySavingsRate {
    if (currentMonthIncome <= 0) return 0;
    final retained =
        (currentMonthIncome - currentMonthExpense).clamp(0, double.infinity);
    return ((retained / currentMonthIncome) * 100).clamp(0, 100);
  }

  Map<String, double> get currentMonthSpendByCategory {
    final map = <String, double>{};
    for (final tx in currentMonthTransactions) {
      if (tx.isNetOutflow) {
        map[tx.categoryId] = (map[tx.categoryId] ?? 0) + tx.amount;
      }
    }
    return map;
  }

  List<BudgetModel> get currentMonthBudgets {
    final key = currentMonthKey;
    return _budgets.where((b) => b.monthKey == key).toList();
  }

  double get totalUnpaidBills => _billsDebts
      .where((b) =>
          b.kind == BillDebtKind.bill && b.status != SettlementStatus.paid)
      .fold(0.0, (sum, b) => sum + b.remainingAmount);

  double get totalUnpaidDebts => _billsDebts
      .where((b) =>
          b.kind == BillDebtKind.debt && b.status != SettlementStatus.paid)
      .fold(0.0, (sum, b) => sum + b.remainingAmount);

  double get totalUnpaidReceivables => _billsDebts
      .where((b) =>
          b.kind == BillDebtKind.receivable &&
          b.status != SettlementStatus.paid)
      .fold(0.0, (sum, b) => sum + b.remainingAmount);

  /// Savings goals nearing or past deadline (<= 7 days) that are still incomplete.
  int get savingsAlertCount {
    final now = DateTime.now();
    return _savingsGoals.where((g) {
      if (g.isCompleted || g.deadline == null) return false;
      return g.deadline!.difference(now).inDays <= 7;
    }).length;
  }

  /// Current-month budgets nearing or exceeding their spending limit.
  int get budgetAlertCount {
    final spendMap = currentMonthSpendByCategory;
    return currentMonthBudgets.where((b) {
      final h = b.evaluateHealth(spendMap[b.categoryId] ?? 0);
      return h == BudgetHealth.warning || h == BudgetHealth.exceeded;
    }).length;
  }

  /// Unpaid bills/debts due within 5 days or overdue.
  int get billsAlertCount {
    return _billsDebts.where((item) {
      if (item.status == SettlementStatus.paid) return false;
      return item.daysUntilDue <= 5;
    }).length;
  }

  /// Unsettled entrusted funds whose wallet balance dropped below held amount
  /// or that have been held for 30+ days without settlement.
  int get entrustedAlertCount {
    final now = DateTime.now();
    final heldPerWallet = <String, double>{};
    for (final f in _entrustedFunds) {
      if (!f.isSettled && f.remainingAmount > 0) {
        heldPerWallet[f.walletId] =
            (heldPerWallet[f.walletId] ?? 0) + f.remainingAmount;
      }
    }
    return _entrustedFunds.where((f) {
      if (f.isSettled || f.remainingAmount <= 0) return false;
      final walletBal = walletsById[f.walletId]?.balance ?? 0;
      final walletShort = walletBal < (heldPerWallet[f.walletId] ?? 0);
      final stale = now.difference(f.createdAt).inDays >= 30;
      return walletShort || stale;
    }).length;
  }

  List<FinanceAlert> get activeAlerts {
    final alerts = <FinanceAlert>[];
    final spendMap = currentMonthSpendByCategory;

    for (final b in currentMonthBudgets) {
      final spent = spendMap[b.categoryId] ?? 0;
      final health = b.evaluateHealth(spent);
      final cat = CategoryCatalog.byId(b.categoryId);
      if (health == BudgetHealth.exceeded) {
        alerts.add(
          FinanceAlert(
            id: 'budget_${b.id}',
            title: 'Budget ${cat.label} Terlampaui',
            subtitle:
                'Terpakai ${SakuFormatters.rupiah(spent)} dari limit ${SakuFormatters.rupiah(b.limitAmount)}',
            isCritical: true,
          ),
        );
      } else if (health == BudgetHealth.warning) {
        final pct = ((spent / b.limitAmount) * 100).round();
        alerts.add(
          FinanceAlert(
            id: 'budget_${b.id}',
            title: 'Budget ${cat.label} $pct% Terpakai',
            subtitle:
                'Sisa ${SakuFormatters.rupiah(b.limitAmount - spent)} untuk bulan ini',
            isCritical: false,
          ),
        );
      }
    }

    for (final item in _billsDebts) {
      if (item.status == SettlementStatus.paid) continue;
      final days = item.daysUntilDue;
      if (days <= 5) {
        alerts.add(
          FinanceAlert(
            id: 'bill_${item.id}',
            title: days < 0
                ? '${item.title} Terlambat ${days.abs()} hari'
                : days == 0
                    ? '${item.title} Jatuh Tempo Hari Ini'
                    : '${item.title} Jatuh Tempo $days Hari Lagi',
            subtitle:
                '${item.counterparty} - ${SakuFormatters.rupiah(item.remainingAmount)}',
            isCritical: days <= 1,
          ),
        );
      }
    }
    return alerts;
  }

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();
    try {
      final snapshot = await _repository.loadSnapshot();
      _wallets = [...snapshot.wallets]
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      _transactions = [...snapshot.transactions]
        ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
      _savingsGoals = [...snapshot.savingsGoals];
      _budgets = [...snapshot.budgets];
      _billsDebts = [...snapshot.billsDebts]
        ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
      _entrustedFunds = [...snapshot.entrustedFunds]
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      _plannedPurchases = [...snapshot.plannedPurchases]
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      await _loadPrivacyPrefs();
      _lastError = null;
    } catch (e) {
      _lastError = 'Gagal memuat data: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _loadPrivacyPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedIds = prefs.getStringList(_hiddenWalletsPrefKey) ?? const [];
      _hiddenWalletIds = savedIds.toSet();
      _hideTotalWalletBalance =
          prefs.getBool(_hideTotalWalletPrefKey) ?? false;
      _allowanceCycleDay = prefs.getInt(_allowanceCycleDayPrefKey);
      final now = DateTime.now();
      final savedAllowance = DateTime.tryParse(
        prefs.getString(_nextAllowancePrefKey) ?? '',
      );
      if (savedAllowance != null &&
          savedAllowance.isAfter(now.subtract(const Duration(days: 1)))) {
        _nextAllowanceDate = savedAllowance;
        _hasSavedAllowanceDate = true;
      } else if (_allowanceCycleDay != null) {
        // Gajian yang lalu sudah lewat, jadi lanjut ke bulan berikutnya.
        _nextAllowanceDate = Payday.nextAfter(now, _allowanceCycleDay!);
      }
      final savedDismissed =
          prefs.getStringList(_dismissedCheckInsPrefKey) ?? const [];
      _dismissedCheckInWeeks = savedDismissed.toSet();
    } catch (_) {
      // Non-fatal if local preferences are unavailable.
    }
  }

  Future<void> _savePrivacyPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        _hiddenWalletsPrefKey,
        _hiddenWalletIds.toList(),
      );
      await prefs.setBool(_hideTotalWalletPrefKey, _hideTotalWalletBalance);
      await prefs.setString(
        _nextAllowancePrefKey,
        _nextAllowanceDate.toIso8601String(),
      );
      if (_allowanceCycleDay != null) {
        await prefs.setInt(_allowanceCycleDayPrefKey, _allowanceCycleDay!);
      }
      await prefs.setStringList(
        _dismissedCheckInsPrefKey,
        _dismissedCheckInWeeks.toList(),
      );
    } catch (_) {
      // Non-fatal if local preferences are unavailable.
    }
  }

  Future<void> setNextAllowanceDate(DateTime date) async {
    _nextAllowanceDate = DateTime(date.year, date.month, date.day);
    notifyListeners();
    await _savePrivacyPrefs();
  }

  void setScannerDraft(ScannerPrefillDraft? draft) {
    _pendingScannerDraft = draft;
    notifyListeners();
  }

  ScannerPrefillDraft? consumeScannerDraft() {
    final draft = _pendingScannerDraft;
    _pendingScannerDraft = null;
    return draft;
  }

  Future<void> toggleWalletBalanceHidden(String walletId) async {
    if (_hiddenWalletIds.contains(walletId)) {
      _hiddenWalletIds = {..._hiddenWalletIds}..remove(walletId);
      if (_hideTotalWalletBalance && !areAllWalletBalancesHidden) {
        _hideTotalWalletBalance = false;
      }
    } else {
      _hiddenWalletIds = {..._hiddenWalletIds, walletId};
    }
    notifyListeners();
    await _savePrivacyPrefs();
  }

  Future<void> toggleAllWalletBalancesHidden() async {
    if (isTotalWalletBalanceHidden) {
      _hiddenWalletIds = <String>{};
      _hideTotalWalletBalance = false;
    } else {
      _hiddenWalletIds = _wallets.map((w) => w.id).toSet();
      _hideTotalWalletBalance = true;
    }
    notifyListeners();
    await _savePrivacyPrefs();
  }

  Future<void> syncNow() async {
    _shared?.reconnect();
    _isSyncing = true;
    notifyListeners();
    await initialize();
    _isSyncing = false;
    notifyListeners();
  }

  Future<void> _persistLocal() async {
    await _repository.saveLocalSnapshot(
      FinanceSnapshot(
        wallets: _wallets,
        transactions: _transactions,
        savingsGoals: _savingsGoals,
        budgets: _budgets,
        billsDebts: _billsDebts,
        entrustedFunds: _entrustedFunds,
        plannedPurchases: _plannedPurchases,
      ),
    );
  }

  // =========================================================================
  // Transactions & Receipt Saves
  // =========================================================================

  Future<TransactionModel> addTransaction({
    required String walletId,
    String? destinationWalletId,
    required String title,
    String? merchant,
    required String categoryId,
    required TransactionType type,
    required double amount,
    double discountAmount = 0,
    bool isEntrusted = false,
    String? note,
    DateTime? occurredAt,
    bool isFromReceipt = false,
    List<ReceiptLineItem> receiptItems = const [],
    String? receiptRawText,
  }) async {
    final tx = TransactionModel(
      id: _uuid.v4(),
      walletId: walletId,
      destinationWalletId: destinationWalletId,
      title: title.trim().isEmpty
          ? CategoryCatalog.byId(categoryId).label
          : title.trim(),
      merchant: merchant,
      categoryId: categoryId,
      type: type,
      amount: amount,
      discountAmount: discountAmount < 0 ? 0 : discountAmount,
      isEntrusted: isEntrusted,
      note: note,
      occurredAt: occurredAt ?? DateTime.now(),
      isFromReceipt: isFromReceipt,
      receiptItems: receiptItems,
      receiptRawText: receiptRawText,
    );

    if (await _recordShared(tx)) return tx;

    _transactions = [tx, ..._transactions]
      ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));

    // Update affected wallet balances
    final updatedWallets = <WalletModel>[];
    for (final w in _wallets) {
      if (w.id == walletId) {
        final delta = type == TransactionType.income ? amount : -amount;
        final next = w.copyWith(balance: w.balance + delta);
        updatedWallets.add(next);
        await _repository.upsertWallet(next);
      } else if (type == TransactionType.transfer &&
          destinationWalletId != null &&
          w.id == destinationWalletId) {
        final next = w.copyWith(balance: w.balance + amount);
        updatedWallets.add(next);
        await _repository.upsertWallet(next);
      } else {
        updatedWallets.add(w);
      }
    }
    _wallets = updatedWallets;

    await _persistLocal();
    await _repository.insertTransaction(tx);
    notifyListeners();
    return tx;
  }

  /// Mencatat ke dompet bersama kalau salah satu ujungnya dompet bersama.
  /// Hasilnya true kalau tidak ada dompet pribadi yang ikut berubah.
  ///
  /// Setoran dan tarikan dicatat di kedua sisi dengan ID yang sama. Di sisi
  /// pribadi bentuknya tetap transfer, jadi tidak terhitung sebagai belanja
  /// atau pemasukan.
  Future<bool> _recordShared(TransactionModel tx) async {
    final shared = _shared;
    if (shared == null) return false;
    final from = shared.owns(tx.walletId);
    final to = shared.owns(tx.destinationWalletId);
    if (!from && !to) return false;

    if (to) {
      await shared.record(
        tx.destinationWalletId!,
        TransactionModel(
          id: tx.id,
          walletId: tx.destinationWalletId!,
          title: 'Setoran',
          categoryId: 'other_income',
          type: TransactionType.income,
          amount: tx.amount,
          note: tx.note,
          occurredAt: tx.occurredAt,
        ),
      );
    }
    if (!from) return false;
    final toPersonal = tx.destinationWalletId != null && !to;
    await shared.record(
      tx.walletId,
      toPersonal
          ? tx.copyWith(destinationWalletId: SharedEntry.personalWalletId)
          : tx,
    );
    return !toPersonal;
  }

  /// Menghapus catatan di dompet bersama, beserta sisi pribadinya kalau
  /// catatan itu setoran atau tarikan dari dompet sendiri.
  Future<void> deleteSharedEntry(String walletId, String entryId) async {
    if (_transactions.any((t) => t.id == entryId)) {
      await deleteTransaction(entryId);
    } else {
      await _shared?.removeEntry(walletId, entryId);
    }
  }

  Future<void> deleteTransaction(String txId) async {
    final idx = _transactions.indexWhere((t) => t.id == txId);
    if (idx == -1) return;
    final tx = _transactions[idx];

    _transactions = [..._transactions]..removeAt(idx);

    // Roll back wallet balances
    final updatedWallets = <WalletModel>[];
    for (final w in _wallets) {
      if (w.id == tx.walletId) {
        final delta = tx.type == TransactionType.income ? -tx.amount : tx.amount;
        final next = w.copyWith(balance: w.balance + delta);
        updatedWallets.add(next);
        await _repository.upsertWallet(next);
      } else if (tx.type == TransactionType.transfer &&
          tx.destinationWalletId != null &&
          w.id == tx.destinationWalletId) {
        final next = w.copyWith(balance: w.balance - tx.amount);
        updatedWallets.add(next);
        await _repository.upsertWallet(next);
      } else {
        updatedWallets.add(w);
      }
    }
    _wallets = updatedWallets;

    await _persistLocal();
    await _repository.deleteTransaction(txId);
    for (final side in [tx.walletId, ?tx.destinationWalletId]) {
      if (_shared?.owns(side) ?? false) await _shared!.removeEntry(side, txId);
    }
    notifyListeners();
  }

  // =========================================================================
  // Multi-Wallets
  // =========================================================================

  Future<WalletModel> addWallet({
    required String name,
    required WalletType type,
    required String accountSuffix,
    required double initialBalance,
    required WalletCardTheme theme,
  }) async {
    final wallet = WalletModel(
      id: _uuid.v4(),
      name: name.trim(),
      type: type,
      accountSuffix: accountSuffix.trim().isEmpty ? '0001' : accountSuffix.trim(),
      balance: initialBalance,
      theme: theme,
      sortOrder: _wallets.length,
    );

    _wallets = [..._wallets, wallet];
    await _persistLocal();
    await _repository.upsertWallet(wallet);
    notifyListeners();
    return wallet;
  }

  Future<void> toggleWalletFreeze(String walletId) async {
    final idx = _wallets.indexWhere((w) => w.id == walletId);
    if (idx == -1) return;
    final updated = _wallets[idx].copyWith(isFrozen: !_wallets[idx].isFrozen);
    _wallets = [..._wallets]..[idx] = updated;
    await _persistLocal();
    await _repository.upsertWallet(updated);
    notifyListeners();
  }

  Future<void> toggleWalletActive(String walletId, bool value) async {
    final idx = _wallets.indexWhere((w) => w.id == walletId);
    if (idx == -1) return;
    final updated = _wallets[idx].copyWith(isActive: value);
    _wallets = [..._wallets]..[idx] = updated;
    await _persistLocal();
    await _repository.upsertWallet(updated);
    notifyListeners();
  }

  Future<void> updateWalletBalance(String walletId, double newBalance) async {
    final idx = _wallets.indexWhere((w) => w.id == walletId);
    if (idx == -1) return;
    final updated = _wallets[idx].copyWith(balance: newBalance);
    _wallets = [..._wallets]..[idx] = updated;
    await _persistLocal();
    await _repository.upsertWallet(updated);
    notifyListeners();
  }

  // =========================================================================
  // Savings Goals & Deposits
  // =========================================================================

  Future<SavingsGoalModel> addSavingsGoal({
    required String title,
    required double targetAmount,
    double initialAmount = 0,
    DateTime? deadline,
    required String colorHex,
    required String iconKey,
    String? note,
  }) async {
    final goal = SavingsGoalModel(
      id: _uuid.v4(),
      title: title.trim(),
      targetAmount: targetAmount,
      currentAmount: initialAmount,
      deadline: deadline,
      colorHex: colorHex,
      iconKey: iconKey,
      note: note,
    );

    _savingsGoals = [goal, ..._savingsGoals];
    await _persistLocal();
    await _repository.upsertSavingsGoal(goal);
    notifyListeners();
    return goal;
  }

  Future<SavingsGoalModel?> updateSavingsGoal({
    required String goalId,
    required String title,
    required double targetAmount,
    required double currentAmount,
    DateTime? deadline,
    bool clearDeadline = false,
    required String colorHex,
    required String iconKey,
    String? note,
  }) async {
    final idx = _savingsGoals.indexWhere((g) => g.id == goalId);
    if (idx == -1) return null;

    final updated = _savingsGoals[idx].copyWith(
      title: title.trim(),
      targetAmount: targetAmount,
      currentAmount: currentAmount < 0 ? 0 : currentAmount,
      deadline: deadline,
      clearDeadline: clearDeadline,
      colorHex: colorHex,
      iconKey: iconKey,
      note: note,
    );

    _savingsGoals = [..._savingsGoals]..[idx] = updated;
    await _persistLocal();
    await _repository.upsertSavingsGoal(updated);
    notifyListeners();
    return updated;
  }

  Future<void> contributeToSavingsGoal({
    required String goalId,
    required String walletId,
    required double amount,
    String? note,
  }) async {
    final idx = _savingsGoals.indexWhere((g) => g.id == goalId);
    if (idx == -1) return;

    final goal = _savingsGoals[idx];
    final contribution = SavingsContribution(
      id: _uuid.v4(),
      goalId: goalId,
      walletId: walletId,
      amount: amount,
      note: note,
      contributedAt: DateTime.now(),
    );

    final updatedGoal = goal.copyWith(
      currentAmount: goal.currentAmount + amount,
      contributions: [contribution, ...goal.contributions],
    );
    _savingsGoals = [..._savingsGoals]..[idx] = updatedGoal;

    await addTransaction(
      walletId: walletId,
      title: 'Tabungan: ${goal.title}',
      merchant: 'Target Tabungan',
      categoryId: 'savings_out',
      type: TransactionType.savings,
      amount: amount,
      note: note ?? 'Setoran ke ${goal.title}',
    );

    await _repository.upsertSavingsGoal(updatedGoal);
    await _repository.insertSavingsContribution(contribution);
    await _persistLocal();
    notifyListeners();
  }

  Future<void> deleteSavingsGoal(String goalId) async {
    _savingsGoals = _savingsGoals.where((g) => g.id != goalId).toList();
    await _persistLocal();
    await _repository.deleteSavingsGoal(goalId);
    notifyListeners();
  }

  // =========================================================================
  // Monthly Budgets
  // =========================================================================

  Future<void> upsertBudget({
    required String categoryId,
    required double limitAmount,
    double warningThreshold = 0.80,
  }) async {
    final key = currentMonthKey;
    final idx = _budgets.indexWhere(
      (b) => b.categoryId == categoryId && b.monthKey == key,
    );

    final BudgetModel model;
    if (idx >= 0) {
      model = _budgets[idx].copyWith(
        limitAmount: limitAmount,
        warningThreshold: warningThreshold,
      );
      _budgets = [..._budgets]..[idx] = model;
    } else {
      model = BudgetModel(
        id: _uuid.v4(),
        categoryId: categoryId,
        monthKey: key,
        limitAmount: limitAmount,
        warningThreshold: warningThreshold,
      );
      _budgets = [..._budgets, model];
    }

    await _persistLocal();
    await _repository.upsertBudget(model);
    notifyListeners();
  }

  Future<void> deleteBudget(String budgetId) async {
    _budgets = _budgets.where((b) => b.id != budgetId).toList();
    await _persistLocal();
    await _repository.deleteBudget(budgetId);
    notifyListeners();
  }

  // =========================================================================
  // Recurring Bills, Debts & Receivables
  // =========================================================================

  Future<BillDebtModel> addBillDebt({
    required BillDebtKind kind,
    required String title,
    required String counterparty,
    required double amount,
    required DateTime dueDate,
    bool isRecurring = false,
    String? note,
  }) async {
    final item = BillDebtModel(
      id: _uuid.v4(),
      kind: kind,
      title: title.trim(),
      counterparty: counterparty.trim(),
      categoryId: kind == BillDebtKind.bill
          ? 'bills'
          : kind == BillDebtKind.receivable
              ? 'other_income'
              : 'other_expense',
      amount: amount,
      dueDate: dueDate,
      isRecurring: isRecurring,
      recurrenceDay: isRecurring ? dueDate.day : null,
      note: note,
    );

    _billsDebts = [..._billsDebts, item]
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    await _persistLocal();
    await _repository.upsertBillDebt(item);
    notifyListeners();
    return item;
  }

  Future<void> settleBillDebt({
    required String id,
    required String walletId,
    double? customAmount,
  }) async {
    final idx = _billsDebts.indexWhere((b) => b.id == id);
    if (idx == -1) return;

    final item = _billsDebts[idx];
    final payNow = (customAmount ?? item.remainingAmount)
        .clamp(0.0, item.remainingAmount);
    if (payNow <= 0) return;

    final newPaid = item.paidAmount + payNow;
    final nextStatus = newPaid >= item.amount
        ? SettlementStatus.paid
        : SettlementStatus.partial;

    final updated = item.copyWith(
      paidAmount: newPaid,
      status: nextStatus,
    );
    _billsDebts = [..._billsDebts]..[idx] = updated;

    final txType = item.kind == BillDebtKind.receivable
        ? TransactionType.income
        : TransactionType.expense;

    await addTransaction(
      walletId: walletId,
      title: item.kind == BillDebtKind.receivable
          ? 'Pelunasan Piutang: ${item.title}'
          : 'Bayar: ${item.title}',
      merchant: item.counterparty,
      categoryId: item.categoryId,
      type: txType,
      amount: payNow,
      note: 'Pembayaran ${item.kind.label} (${item.counterparty})',
    );

    await _repository.upsertBillDebt(updated);
    await _persistLocal();
    notifyListeners();
  }

  Future<void> deleteBillDebt(String id) async {
    _billsDebts = _billsDebts.where((b) => b.id != id).toList();
    await _persistLocal();
    await _repository.deleteBillDebt(id);
    notifyListeners();
  }

  // =========================================================================
  // Uang Titipan (Entrusted / Earmarked Funds)
  // =========================================================================

  Future<EntrustedFundModel> addEntrustedFund({
    required String walletId,
    required String title,
    required String ownerName,
    required EntrustedPurpose purpose,
    required double amount,
    bool addToWalletBalance = true,
    String? note,
  }) async {
    final fund = EntrustedFundModel(
      id: _uuid.v4(),
      walletId: walletId,
      title: title.trim(),
      ownerName: ownerName.trim().isEmpty ? 'Titipan' : ownerName.trim(),
      purpose: purpose,
      amount: amount,
      releasedAmount: 0,
      isSettled: false,
      note: note,
      createdAt: DateTime.now(),
    );

    _entrustedFunds = [fund, ..._entrustedFunds];

    if (addToWalletBalance) {
      await addTransaction(
        walletId: walletId,
        title: 'Titipan: ${fund.title}',
        merchant: fund.ownerName,
        categoryId: 'other_income',
        type: TransactionType.income,
        amount: amount,
        isEntrusted: true,
        note: note ?? 'Dana titipan (${purpose.label}) — tidak dihitung saldo bebas',
      );
    }

    await _persistLocal();
    await _repository.upsertEntrustedFund(fund);
    notifyListeners();
    return fund;
  }

  Future<void> releaseEntrustedFund({
    required String id,
    double? customAmount,
    bool deductWalletBalance = true,
    String? note,
  }) async {
    final idx = _entrustedFunds.indexWhere((f) => f.id == id);
    if (idx == -1) return;

    final fund = _entrustedFunds[idx];
    final releaseNow =
        (customAmount ?? fund.remainingAmount).clamp(0.0, fund.remainingAmount);
    if (releaseNow <= 0) return;

    final newReleased = fund.releasedAmount + releaseNow;
    final settled = newReleased >= fund.amount;
    final updated = fund.copyWith(
      releasedAmount: settled ? fund.amount : newReleased,
      isSettled: settled,
    );
    _entrustedFunds = [..._entrustedFunds]..[idx] = updated;

    if (deductWalletBalance) {
      await addTransaction(
        walletId: fund.walletId,
        title: 'Bayar Titipan: ${fund.title}',
        merchant: fund.ownerName,
        categoryId: 'other_expense',
        type: TransactionType.expense,
        amount: releaseNow,
        isEntrusted: true,
        note: note ?? 'Pencairan dana titipan (${fund.ownerName})',
      );
    }

    await _persistLocal();
    await _repository.upsertEntrustedFund(updated);
    notifyListeners();
  }

  Future<void> deleteEntrustedFund(String id) async {
    _entrustedFunds = _entrustedFunds.where((f) => f.id != id).toList();
    await _persistLocal();
    await _repository.deleteEntrustedFund(id);
    notifyListeners();
  }

  // =========================================================================
  // Coba Dulu (Saved Purchase Simulations)
  // =========================================================================

  Future<PlannedPurchaseModel> savePlannedPurchase({
    required String title,
    required String categoryId,
    required double price,
    double? alternativePrice,
    required DateTime reviewDate,
    String? note,
  }) async {
    final item = PlannedPurchaseModel(
      id: _uuid.v4(),
      title: title.trim(),
      categoryId: categoryId,
      price: price,
      alternativePrice:
          (alternativePrice != null && alternativePrice > 0) ? alternativePrice : null,
      reviewDate: reviewDate,
      status: PlannedPurchaseStatus.saved,
      note: note,
      createdAt: DateTime.now(),
    );

    _plannedPurchases = [item, ..._plannedPurchases];
    await _persistLocal();
    await _repository.upsertPlannedPurchase(item);
    notifyListeners();
    return item;
  }

  Future<void> markPlannedPurchaseStatus(
    String id,
    PlannedPurchaseStatus status,
  ) async {
    final idx = _plannedPurchases.indexWhere((p) => p.id == id);
    if (idx == -1) return;
    final updated = _plannedPurchases[idx].copyWith(status: status);
    _plannedPurchases = [..._plannedPurchases]..[idx] = updated;
    await _persistLocal();
    await _repository.upsertPlannedPurchase(updated);
    notifyListeners();
  }

  Future<void> deletePlannedPurchase(String id) async {
    _plannedPurchases = _plannedPurchases.where((p) => p.id != id).toList();
    await _persistLocal();
    await _repository.deletePlannedPurchase(id);
    notifyListeners();
  }

  // =========================================================================
  // Susun Ulang (Apply Plan Recovery Adjustments)
  // =========================================================================

  Future<void> applyReplanAdjustments({
    required int delayDays,
    required Map<String, double> budgetTrimById,
  }) async {
    if (delayDays > 0) {
      _nextAllowanceDate = _nextAllowanceDate.add(Duration(days: delayDays));
      await _savePrivacyPrefs();
    }

    for (final entry in budgetTrimById.entries) {
      if (entry.value <= 0) continue;
      final idx = _budgets.indexWhere((b) => b.id == entry.key);
      if (idx == -1) continue;
      final existing = _budgets[idx];
      final spent = currentMonthSpendByCategory[existing.categoryId] ?? 0;
      final minAllowed = spent > 10000 ? spent : 10000.0;
      final nextLimit = (existing.limitAmount - entry.value)
          .clamp(minAllowed, existing.limitAmount);
      if (nextLimit < existing.limitAmount) {
        final updated = existing.copyWith(limitAmount: nextLimit);
        _budgets = [..._budgets]..[idx] = updated;
        await _repository.upsertBudget(updated);
      }
    }

    await _persistLocal();
    notifyListeners();
  }

  // =========================================================================
  // Check-in Mingguan (1 Temuan, 1 Tindakan)
  // =========================================================================

  Future<void> dismissWeeklyCheckIn(String weekKey) async {
    _dismissedCheckInWeeks = {..._dismissedCheckInWeeks, weekKey};
    notifyListeners();
    await _savePrivacyPrefs();
  }

  Future<void> adoptWeeklyCheckInPlan(WeeklyCheckInInsight insight) async {
    if (insight.suggestedNextMonthlyBudget > 0) {
      await upsertBudget(
        categoryId: insight.categoryId,
        limitAmount: insight.suggestedNextMonthlyBudget,
      );
    }
    _dismissedCheckInWeeks = {..._dismissedCheckInWeeks, insight.weekKey};
    notifyListeners();
    await _savePrivacyPrefs();
  }

  // =========================================================================
  // Reports Export (CSV & Excel)
  // =========================================================================

  Future<ExportResult> exportToCsv({bool shareFile = true}) {
    return ReportExporter.exportCsv(
      transactions: _transactions,
      walletsById: walletsById,
      shareFile: shareFile,
    );
  }

  Future<ExportResult> exportToExcel({bool shareFile = true}) {
    return ReportExporter.exportExcel(
      wallets: _wallets,
      transactions: _transactions,
      savingsGoals: _savingsGoals,
      budgets: currentMonthBudgets,
      billsDebts: _billsDebts,
      monthlySpendByCategory: currentMonthSpendByCategory,
      shareFile: shareFile,
    );
  }

  Future<void> resetDemoData() async {
    await _repository.resetLocalDemo();
    await initialize();
  }

  /// Clears in-memory financial state immediately on sign-out so previous
  /// user data never flashes on screen for the next account.
  void clearSessionState() {
    _wallets = [];
    _transactions = [];
    _savingsGoals = [];
    _budgets = [];
    _billsDebts = [];
    _entrustedFunds = [];
    _plannedPurchases = [];
    _pendingScannerDraft = null;
    _isLoading = true;
    notifyListeners();
  }

  Future<void> deleteAllCloudDataForCurrentUser() async {
    await _shared?.leaveAllForAccountDeletion();
    await _repository.deleteAllCloudDataForCurrentUser();
    clearSessionState();
  }

  /// Memakai tanggal gajian rutin yang baru dipilih di profil.
  Future<void> syncAllowanceCycleDay(int dayOfMonth) async {
    _allowanceCycleDay = dayOfMonth.clamp(1, 31);
    await setNextAllowanceDate(
      Payday.nextAfter(DateTime.now(), _allowanceCycleDay!),
    );
  }

  /// Mengikuti tanggal gajian di profil saat aplikasi dibuka, misalnya setelah
  /// diubah dari HP lain. Tanggal yang sengaja digeser sendiri di Rencana tidak
  /// diutak-atik sampai tanggal itu lewat.
  Future<void> adoptAllowanceCycleDay(int dayOfMonth) async {
    final day = dayOfMonth.clamp(1, 31);
    if (_allowanceCycleDay == day) return;
    if (_allowanceCycleDay != null || !_hasSavedAllowanceDate) {
      return syncAllowanceCycleDay(day);
    }
    _allowanceCycleDay = day;
    await _savePrivacyPrefs();
  }
}
