import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../data/index.dart';
import '../../data/payment_link.dart';
import 'package:sakuflow/src/lib/index.dart';
import 'package:sakuflow/src/lib/payday.dart';
import 'package:sakuflow/src/lib/product_analytics.dart';
import 'package:sakuflow/src/lib/receipt_header_reader.dart';
import 'package:sakuflow/src/lib/voice_transaction_parser.dart';

import 'shared_wallet_provider.dart';

/// Perubahan yang harus tersimpan bersama sebuah catatan.
typedef LinkedChange = ({
  VoidCallback change,
  void Function(CloudChanges changes) cloud,
});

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
      _repository =
          repository ??
          FinanceRepository(
            firestore: FirebaseBootstrap.firestoreOrNull,
            auth: FirebaseBootstrap.authOrNull,
          ) {
    shared?.addListener(notifyListeners);
    _repository.onLateFailure = _handleLateFailure;
    _repository.onPendingWriteCountChanged = _handlePendingWriteCountChanged;
  }

  final FinanceRepository _repository;
  bool _isDisposed = false;

  /// Dompet bersama. Ikut muncul di pilihan dompet, tetapi saldo dan
  /// catatannya tidak pernah masuk hitungan pribadi.
  final SharedWalletProvider? _shared;

  @override
  void notifyListeners() {
    _invalidateDerivedCache();
    super.notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _shared?.removeListener(notifyListeners);
    super.dispose();
  }

  // Cache hasil turunan yang di-invalidasi otomatis setiap data berubah atau
  // hari berganti, supaya rebuild UI tidak menyapu seluruh riwayat berulang kali.
  int _cachedDayStamp = -1;
  List<WalletModel>? _cachedWallets;
  List<WalletModel>? _cachedRecordWallets;
  List<WalletModel>? _cachedActiveWallets;
  Map<String, WalletModel>? _cachedWalletsById;
  List<TransactionModel>? _cachedTransactions;
  List<KnownMerchant>? _cachedKnownMerchants;
  List<SpokenHabit>? _cachedSpokenHabits;
  List<TransactionModel>? _cachedCurrentMonthTransactions;
  Map<String, double>? _cachedCurrentMonthSpendByCategory;
  List<BudgetModel>? _cachedCurrentMonthBudgets;
  double? _cachedTotalBalance;
  double? _cachedTotalEntrustedHeld;
  double? _cachedCurrentMonthExpense;
  double? _cachedCurrentMonthIncome;
  double? _cachedCurrentMonthSavingsFlow;
  double? _cachedCurrentMonthVoucherSavings;
  int? _cachedCurrentMonthVoucherCount;
  SafeToSpendSummary? _cachedSafeToSpendSummary;
  WeeklyCheckInInsight? _cachedWeeklyCheckInInsight;
  bool _hasCachedWeeklyCheckIn = false;
  LoggingStreakSummary? _cachedLoggingStreak;
  List<FinanceAlert>? _cachedActiveAlerts;

  void _invalidateDerivedCache() {
    _cachedDayStamp = -1;
    _cachedWallets = null;
    _cachedRecordWallets = null;
    _cachedActiveWallets = null;
    _cachedWalletsById = null;
    _cachedTransactions = null;
    _cachedSummary = null;
    _cachedKnownMerchants = null;
    _cachedSpokenHabits = null;
    _cachedCurrentMonthTransactions = null;
    _cachedCurrentMonthSpendByCategory = null;
    _cachedCurrentMonthBudgets = null;
    _cachedTotalBalance = null;
    _cachedTotalEntrustedHeld = null;
    _cachedCurrentMonthExpense = null;
    _cachedCurrentMonthIncome = null;
    _cachedCurrentMonthSavingsFlow = null;
    _cachedCurrentMonthVoucherSavings = null;
    _cachedCurrentMonthVoucherCount = null;
    _cachedSafeToSpendSummary = null;
    _cachedWeeklyCheckInInsight = null;
    _hasCachedWeeklyCheckIn = false;
    _cachedLoggingStreak = null;
    _cachedActiveAlerts = null;
  }

  void _ensureFreshDayCache() {
    final now = DateTime.now();
    final stamp = now.year * 10000 + now.month * 100 + now.day;
    if (_cachedDayStamp != stamp) {
      _invalidateDerivedCache();
      _cachedDayStamp = stamp;
    }
  }

  final Uuid _uuid = const Uuid();

  static const _hiddenWalletsPrefKey = 'sakuflow_hidden_wallet_ids_v1';
  static const _hideTotalWalletPrefKey =
      'sakuflow_hide_total_wallet_balance_v1';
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
  FinanceSummary? _cachedSummary;
  FinanceSummary get summary =>
      _cachedSummary ??= FinanceSummary.fromTransactions(_transactions);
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
      return DateTime(
        now.year,
        now.month,
        now.day,
      ).add(const Duration(days: 14));
    }
    return firstNextMonth;
  }

  bool _isLoading = true;
  bool _isSyncing = false;
  bool _hasInitializedOnce = false;
  bool _isOfflineDetected = false;
  int _pendingSyncCount = 0;
  Future<void>? _inFlightInit;
  String? _lastError;
  bool _loadFailed = false;

  bool get isLoading => _isLoading;
  bool get isSyncing => _isSyncing;
  bool get hasLoadedAllHistory => _hasInitializedOnce;
  bool get isManualOfflineMode => _repository.isManualOfflineMode;
  bool get isOffline =>
      isCloudSyncActive && (isManualOfflineMode || _isOfflineDetected);
  int get pendingSyncCount => _pendingSyncCount;
  bool get hasPendingSync => _pendingSyncCount > 0;
  DateTime? get lastSyncedAt => _repository.lastSyncedAt;
  String? get lastError => _lastError;

  void _handlePendingWriteCountChanged(int count) {
    if (_isDisposed) return;
    _pendingSyncCount = count;
    if (count > 0) {
      _isOfflineDetected = true;
    } else if (!isManualOfflineMode) {
      _isOfflineDetected = false;
    }
    notifyListeners();
  }

  /// Mengaktifkan atau menonaktifkan Mode Offline manual (hemat kuota /
  /// kerja tanpa sinyal). Saat dimatikan, antrean perubahan langsung dikirim
  /// lalu data disegarkan dari cloud.
  Future<void> setManualOfflineMode(bool enabled) async {
    await _repository.setManualOfflineMode(enabled);
    if (_isDisposed) return;
    if (enabled) {
      _isOfflineDetected = true;
      notifyListeners();
      return;
    }
    _isOfflineDetected = false;
    notifyListeners();
    if (isCloudSyncActive) {
      await syncNow();
    }
  }

  /// Belum ada catatan yang bisa ditampilkan sama sekali, misalnya HP baru
  /// yang belum tersambung ke internet.
  bool get loadFailed => _loadFailed;

  String? _notice;

  /// Kabar yang perlu ditampilkan satu kali, misalnya tulisan yang sempat
  /// mengantre ternyata ditolak server.
  String? takeNotice() {
    final notice = _notice;
    _notice = null;
    return notice;
  }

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

  List<WalletModel> get wallets =>
      _cachedWallets ??= List.unmodifiable(_wallets);

  /// Dompet yang bisa dipilih saat mencatat: milik sendiri, lalu yang bersama.
  List<WalletModel> get recordWallets =>
      _cachedRecordWallets ??= List.unmodifiable([
        ..._wallets,
        ...?_shared?.wallets.map((w) => w.toWallet()),
      ]);

  List<WalletModel> get activeWallets => _cachedActiveWallets ??= _wallets
      .where((w) => w.isActive)
      .toList(growable: false);

  List<TransactionModel> get transactions =>
      _cachedTransactions ??= List.unmodifiable(_transactions);

  /// Toko yang pernah dicatat, paling sering lebih dulu lalu yang terbaru.
  /// Nama yang baru saja kamu betulkan jadi menang atas salah baca lamanya.
  List<KnownMerchant> get knownMerchants {
    final cached = _cachedKnownMerchants;
    if (cached != null) return cached;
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
    return _cachedKnownMerchants = List.unmodifiable([
      for (final key in keys.take(200))
        (
          name: latest[key]!.merchant!.trim(),
          categoryId: latest[key]!.categoryId,
        ),
    ]);
  }

  /// Nama yang pernah dicatat beserta kategori terakhirnya, yang terbaru lebih
  /// dulu. Catat Suara memakainya untuk mengenali nama yang salah dengar dan
  /// mengikuti kategori yang kamu betulkan.
  List<SpokenHabit> get spokenHabits {
    final cached = _cachedSpokenHabits;
    if (cached != null) return cached;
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
    return _cachedSpokenHabits = habits.values.toList(growable: false);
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

  Map<String, WalletModel> get walletsById => _cachedWalletsById ??=
      Map.unmodifiable({for (final w in recordWallets) w.id: w});

  /// Dompet yang saldonya sudah diisi. Yang belum tidak ikut dijumlahkan.
  Iterable<WalletModel> get _countedWallets =>
      _wallets.where((w) => w.isActive && w.isBalanceKnown);

  /// Dompet aktif yang saldonya belum diisi pemiliknya.
  List<WalletModel> get unfilledWallets => _wallets
      .where((w) => w.isActive && !w.isBalanceKnown)
      .toList(growable: false);

  double get totalBalance => _cachedTotalBalance ??= _countedWallets
      .fold<double>(0.0, (sum, w) => sum + w.balance);

  double get totalEntrustedHeld {
    final cached = _cachedTotalEntrustedHeld;
    if (cached != null) return cached;
    final countedIds = _countedWallets.map((w) => w.id).toSet();
    final value = _entrustedFunds
        .where((f) => !f.isSettled && countedIds.contains(f.walletId))
        .fold<double>(0.0, (sum, f) => sum + f.remainingAmount);
    _cachedTotalEntrustedHeld = value;
    return value;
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

  double get currentMonthVoucherSavings {
    _ensureFreshDayCache();
    return _cachedCurrentMonthVoucherSavings ??= currentMonthTransactions
        .where((t) => !t.isEntrusted && t.discountAmount > 0)
        .fold<double>(0.0, (sum, t) => sum + t.discountAmount);
  }

  double get totalAllTimeVoucherSavings => summary.totalAllTimeVoucherSavings;

  double get totalAllTimeOutflowVoucherSavings =>
      summary.totalAllTimeOutflowVoucherSavings;

  int get totalTransactionCount => _transactions.length;

  int get currentMonthVoucherCount {
    _ensureFreshDayCache();
    return _cachedCurrentMonthVoucherCount ??= currentMonthTransactions
        .where((t) => !t.isEntrusted && t.discountAmount > 0)
        .length;
  }

  SafeToSpendSummary get safeToSpendSummary {
    _ensureFreshDayCache();
    return _cachedSafeToSpendSummary ??=
        FinancePlannerEngine.computeSafeToSpend(
          wallets: _wallets,
          entrustedFunds: _entrustedFunds,
          billsDebts: _billsDebts,
          currentMonthBudgets: currentMonthBudgets,
          currentMonthSpendByCategory: currentMonthSpendByCategory,
          nextAllowanceDate: _nextAllowanceDate,
        );
  }

  WeeklyCheckInInsight? get weeklyCheckInInsight {
    _ensureFreshDayCache();
    if (_hasCachedWeeklyCheckIn) return _cachedWeeklyCheckInInsight;
    _hasCachedWeeklyCheckIn = true;
    return _cachedWeeklyCheckInInsight =
        FinancePlannerEngine.computeWeeklyCheckIn(
          transactions: _transactions,
          currentMonthBudgets: currentMonthBudgets,
          dismissedWeekKeys: _dismissedCheckInWeeks,
        );
  }

  LoggingStreakSummary get loggingStreak {
    _ensureFreshDayCache();
    return _cachedLoggingStreak ??= FinancePlannerEngine.computeLoggingStreak(
      transactions: _transactions,
    );
  }

  double get totalSavingsCollected =>
      _savingsGoals.fold(0.0, (sum, g) => sum + g.currentAmount);

  double get totalSavingsTarget =>
      _savingsGoals.fold(0.0, (sum, g) => sum + g.targetAmount);

  String get currentMonthKey => SakuFormatters.monthKey(DateTime.now());

  List<TransactionModel> get currentMonthTransactions {
    _ensureFreshDayCache();
    final cached = _cachedCurrentMonthTransactions;
    if (cached != null) return cached;
    final now = DateTime.now();
    return _cachedCurrentMonthTransactions = List.unmodifiable(
      _transactions.where(
        (t) => t.occurredAt.year == now.year && t.occurredAt.month == now.month,
      ),
    );
  }

  double get currentMonthExpense {
    _ensureFreshDayCache();
    return _cachedCurrentMonthExpense ??= currentMonthTransactions
        .where((t) => t.isNetOutflow)
        .fold<double>(0.0, (sum, t) => sum + t.amount);
  }

  double get totalAllTimeExpense => summary.totalAllTimeExpense;
  double get totalAllTimeIncome => summary.totalAllTimeIncome;

  double get currentMonthIncome {
    _ensureFreshDayCache();
    return _cachedCurrentMonthIncome ??= currentMonthTransactions
        .where((t) => t.type == TransactionType.income && !t.isEntrusted)
        .fold<double>(0.0, (sum, t) => sum + t.amount);
  }

  double get currentMonthSavingsFlow {
    _ensureFreshDayCache();
    return _cachedCurrentMonthSavingsFlow ??= currentMonthTransactions
        .where((t) => t.type == TransactionType.savings)
        .fold<double>(0.0, (sum, t) => sum + t.amount);
  }

  double get monthlySavingsRate {
    if (currentMonthIncome <= 0) return 0;
    final retained = (currentMonthIncome - currentMonthExpense).clamp(
      0,
      double.infinity,
    );
    return ((retained / currentMonthIncome) * 100).clamp(0, 100);
  }

  Map<String, double> get currentMonthSpendByCategory {
    _ensureFreshDayCache();
    final cached = _cachedCurrentMonthSpendByCategory;
    if (cached != null) return cached;
    final map = <String, double>{};
    for (final tx in currentMonthTransactions) {
      if (tx.isNetOutflow) {
        map[tx.categoryId] = (map[tx.categoryId] ?? 0) + tx.amount;
      }
    }
    return _cachedCurrentMonthSpendByCategory = Map.unmodifiable(map);
  }

  /// Budget yang berlaku bulan ini, termasuk yang diteruskan dari bulan
  /// sebelumnya. Lihat [BudgetModel.activeIn].
  List<BudgetModel> get currentMonthBudgets {
    _ensureFreshDayCache();
    return _cachedCurrentMonthBudgets ??= List.unmodifiable(
      BudgetModel.activeIn(currentMonthKey, _budgets),
    );
  }

  double get totalUnpaidBills => _billsDebts
      .where(
        (b) => b.kind == BillDebtKind.bill && b.status != SettlementStatus.paid,
      )
      .fold(0.0, (sum, b) => sum + b.remainingAmount);

  double get totalUnpaidDebts => _billsDebts
      .where(
        (b) => b.kind == BillDebtKind.debt && b.status != SettlementStatus.paid,
      )
      .fold(0.0, (sum, b) => sum + b.remainingAmount);

  double get totalUnpaidReceivables => _billsDebts
      .where(
        (b) =>
            b.kind == BillDebtKind.receivable &&
            b.status != SettlementStatus.paid,
      )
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
      final wallet = walletsById[f.walletId];
      final walletShort =
          (wallet?.isBalanceKnown ?? true) &&
          (wallet?.balance ?? 0) < (heldPerWallet[f.walletId] ?? 0);
      final stale = now.difference(f.createdAt).inDays >= 30;
      return walletShort || stale;
    }).length;
  }

  List<FinanceAlert> get activeAlerts {
    _ensureFreshDayCache();
    final cached = _cachedActiveAlerts;
    if (cached != null) return cached;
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
    return _cachedActiveAlerts = List.unmodifiable(alerts);
  }

  /// Kalau [isQuiet], layar yang sedang tampil tidak diganti layar memuat.
  /// [withStarters] dijelaskan di [FinanceRepository.loadSnapshot].
  ///
  /// Menyatukan panggilan [initialize] yang datang bersamaan (mis. dari
  /// AuthPage + AppShell saat login) agar tidak menggandakan bacaan Firestore.
  Future<void> initialize({bool isQuiet = false, bool withStarters = true}) {
    final active = _inFlightInit;
    if (active != null) return active;
    final run = _runInitialize(isQuiet: isQuiet, withStarters: withStarters);
    _inFlightInit = run;
    return run.whenComplete(() {
      if (identical(_inFlightInit, run)) _inFlightInit = null;
    });
  }

  Future<void> _runInitialize({
    required bool isQuiet,
    required bool withStarters,
  }) async {
    if (!isQuiet) {
      _isLoading = true;
      notifyListeners();
    }
    try {
      await _repository.loadManualOfflinePreference();
      final revision = _revision;
      final snapshot = await _repository.loadSnapshot(
        withStarters: withStarters,
      );
      if (revision != _revision) return;
      if (isCloudSyncActive && _repository.staleReason == null) {
        await _repository.saveLocalSnapshot(snapshot);
        if (revision != _revision) return;
      }
      _transactions = [...snapshot.transactions]
        ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
      _invalidateDerivedCache();
      _savingsGoals = [...snapshot.savingsGoals];
      _budgets = [...snapshot.budgets];
      _billsDebts = [...snapshot.billsDebts]
        ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
      _entrustedFunds = [...snapshot.entrustedFunds]
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      _wallets = _withoutUnusedStarters(
        [...snapshot.wallets]
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder)),
      );
      _plannedPurchases = [...snapshot.plannedPurchases]
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      _hasInitializedOnce = true;
      await _loadPrivacyPrefs();
      _guestNotes = await _repository.loadGuestNotes();
      _lastError = _repository.staleReason?.message;
      _isOfflineDetected =
          isCloudSyncActive &&
          (_repository.isManualOfflineMode ||
              _repository.staleReason == SaveFailure.offline);
      _loadFailed = false;
    } catch (e) {
      _lastError = e is SaveFailure
          ? e.message
          : 'Catatanmu belum bisa dimuat. Coba lagi sebentar.';
      if (e == SaveFailure.offline || _repository.isManualOfflineMode) {
        _isOfflineDetected = true;
      }
      _loadFailed = !_hasInitializedOnce;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Ekspor dan pemindahan data tamu memerlukan snapshot lengkap.
  Future<void> ensureAllTransactionsLoaded() async {
    await _inFlightInit;
    if (!hasLoadedAllHistory) {
      throw const SaveFailure(
        'Riwayat transaksi belum lengkap. Coba sinkronkan lagi.',
      );
    }
  }

  GuestNotes? get guestNotes => _guestNotes;

  Future<void> moveGuestNotes() async {
    final notes = _guestNotes;
    if (notes == null) return;
    try {
      await ensureAllTransactionsLoaded();
      await _repository.moveGuestNotes(notes, into: _current);
    } finally {
      // Kalau terputus di tengah jalan, sebagian isinya mungkin sudah sampai.
      await initialize(isQuiet: true);
    }
  }

  Future<void> _loadPrivacyPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedIds = prefs.getStringList(_hiddenWalletsPrefKey) ?? const [];
      _hiddenWalletIds = savedIds.toSet();
      _hideTotalWalletBalance = prefs.getBool(_hideTotalWalletPrefKey) ?? false;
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
    if (isManualOfflineMode) {
      await _repository.setManualOfflineMode(false);
    }
    _isSyncing = true;
    notifyListeners();
    try {
      await _repository.flushPendingWrites();
      _shared?.reconnect();
      await initialize(isQuiet: _hasInitializedOnce);
    } finally {
      _isSyncing = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  FinanceSnapshot get _current => FinanceSnapshot(
    wallets: _wallets,
    transactions: _transactions,
    savingsGoals: _savingsGoals,
    budgets: _budgets,
    billsDebts: _billsDebts,
    entrustedFunds: _entrustedFunds,
    plannedPurchases: _plannedPurchases,
  );

  void _show(FinanceSnapshot snapshot) {
    _wallets = snapshot.wallets;
    _transactions = snapshot.transactions;
    _savingsGoals = snapshot.savingsGoals;
    _budgets = snapshot.budgets;
    _billsDebts = snapshot.billsDebts;
    _entrustedFunds = snapshot.entrustedFunds;
    _plannedPurchases = snapshot.plannedPurchases;
    _invalidateDerivedCache();
  }

  int _revision = 0;

  /// Mengubah layar dan simpanan di HP dulu, baru mengirimnya ke server.
  /// Tanpa sinyal, kirimannya mengantre. Kalau server menolak, semuanya
  /// dikembalikan seperti sebelum [change].
  Future<void> _save(
    VoidCallback change,
    void Function(CloudChanges changes) cloud,
  ) async {
    if (isCloudSyncActive && !hasLoadedAllHistory) {
      throw const SaveFailure(
        'Riwayat transaksi belum lengkap. Coba sinkronkan lagi.',
      );
    }
    final before = _current;
    final revision = ++_revision;
    change();
    notifyListeners();
    try {
      await _repository.saveLocalSnapshot(_current);
      await _repository.commit(cloud);
    } catch (_) {
      if (revision == _revision) {
        _show(before);
        await _repository.saveLocalSnapshot(before);
        notifyListeners();
      } else {
        // Sudah ada perubahan lain sesudahnya, jadi samakan dengan server.
        await initialize();
      }
      rethrow;
    }
  }

  /// Tulisan yang sempat mengantre ternyata ditolak server, jadi yang tampil
  /// disamakan lagi dengan isi server.
  void _handleLateFailure(SaveFailure failure) {
    if (_isDisposed) return;
    _notice = 'Catatan terakhir tidak tersimpan. ${failure.message}';
    unawaited(initialize());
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
    RecordingMethod? recordingMethod,
    List<ReceiptLineItem> receiptItems = const [],

    /// Diisi kalau catatan ini membayar tagihan atau mencairkan titipan, lihat
    /// [PaymentLink].
    String? id,

    /// Perubahan lain yang harus tersimpan bersama catatan ini, misalnya
    /// status tagihan yang dilunasi.
    LinkedChange? together,
  }) async {
    final tx = TransactionModel(
      id: id ?? _uuid.v4(),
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
    );

    final sharedFrom = _shared?.owns(tx.walletId) ?? false;
    final sharedTo = _shared?.owns(tx.destinationWalletId) ?? false;
    if (await _recordShared(tx)) {
      if (together != null) await _save(together.change, together.cloud);
      return tx;
    }

    if (_transactions.any((existing) => existing.id == tx.id)) {
      throw const SaveFailure('Catatan ini sudah tersimpan.');
    }
    final shifts = _balanceShifts(tx);
    try {
      await _save(
        () {
          _transactions = [tx, ..._transactions]
            ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
          _applyShifts(shifts);
          together?.change();
        },
        (cloud) {
          cloud.saveTransaction(tx);
          shifts.forEach(cloud.shiftBalance);
          together?.cloud(cloud);
        },
      );
    } catch (_) {
      // Kompensasi bila transfer pribadi <-> dompet bersama gagal di sisi
      // pribadi setelah entri bersama telanjur tertulis.
      if (sharedTo) {
        unawaited(
          _shared!
              .removeEntry(tx.destinationWalletId!, tx.id)
              .catchError((Object _) {}),
        );
      }
      if (sharedFrom) {
        unawaited(
          _shared!.removeEntry(tx.walletId, tx.id).catchError((Object _) {}),
        );
      }
      rethrow;
    }
    final effectiveMethod =
        recordingMethod ??
        (isFromReceipt ? RecordingMethod.receipt : RecordingMethod.manual);
    ProductAnalytics.instance.log(
      ProductEvent.transactionCreated(
        method: effectiveMethod,
        isOffline: isManualOfflineMode,
      ),
    );
    unawaited(
      ProductAnalytics.instance.logFirstTransactionIfNeeded(effectiveMethod),
    );
    return tx;
  }

  /// Pergeseran saldo dompet pribadi akibat satu catatan.
  Map<String, double> _balanceShifts(TransactionModel tx) => {
    for (final w in _wallets)
      if (w.id == tx.walletId)
        w.id: tx.type == TransactionType.income ? tx.amount : -tx.amount
      else if (tx.type == TransactionType.transfer &&
          w.id == tx.destinationWalletId)
        w.id: tx.amount,
  };

  void _applyShifts(Map<String, double> shifts) {
    _wallets = [
      for (final w in _wallets)
        shifts.containsKey(w.id)
            ? w.copyWith(balance: w.balance + shifts[w.id]!)
            : w,
    ];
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
      return deleteTransaction(entryId);
    }
    final entry = _shared
        ?.entriesOf(walletId)
        .where((e) => e.transaction.id == entryId)
        .firstOrNull;
    if (entry == null || !_shared!.canRemove(walletId, entry)) return;
    await _shared.removeEntry(walletId, entryId);
    final linked = _undoOf(entry.transaction);
    if (linked != null) await _save(linked.change, linked.cloud);
  }

  /// Tagihan, tabungan, atau titipan yang ikut berubah saat [tx] dicatat,
  /// supaya bisa dikembalikan saat catatannya dihapus. Null kalau tidak ada.
  ///
  /// `effect` menjelaskan akibatnya sebelum catatannya dihapus.
  ({String effect, VoidCallback change, void Function(CloudChanges) cloud})?
  _undoOf(TransactionModel tx) {
    for (final goal in _savingsGoals) {
      final deposit = PaymentLink.depositOf(goal, tx);
      if (deposit == null) continue;
      final taken = min(deposit.amount, goal.currentAmount);
      return (
        effect: 'Setoran ke "${goal.title}" juga dibatalkan.',
        change: () => _savingsGoals = [
          for (final g in _savingsGoals)
            g.id == goal.id
                ? g.copyWith(
                    currentAmount: g.currentAmount - taken,
                    contributions: [
                      for (final c in g.contributions)
                        if (c.id != deposit.id) c,
                    ],
                  )
                : g,
        ],
        cloud: (cloud) => cloud.removeContribution(deposit, taken),
      );
    }

    for (final item in _billsDebts) {
      if (!PaymentLink.isPaymentFor(item.id, tx.id)) continue;
      final before = item.withPayment(-tx.amount);
      return (
        effect: '"${item.title}" kembali tercatat belum lunas.',
        change: () => _billsDebts = [
          for (final b in _billsDebts) b.id == item.id ? before : b,
        ],
        cloud: (cloud) {
          if (before.id != item.id) cloud.removeBillDebt(item.id);
          cloud.saveBillDebt(before);
        },
      );
    }

    for (final fund in _entrustedFunds) {
      if (PaymentLink.isIntakeOf(fund, tx)) {
        return (
          effect: 'Titipan "${fund.title}" juga dihapus.',
          change: () => _entrustedFunds = [
            for (final f in _entrustedFunds)
              if (f.id != fund.id) f,
          ],
          cloud: (cloud) => cloud.removeEntrustedFund(fund.id),
        );
      }
      if (!PaymentLink.isPaymentFor(fund.id, tx.id)) continue;
      final before = fund.copyWith(
        releasedAmount: max(0, fund.releasedAmount - tx.amount),
        isSettled: false,
      );
      return (
        effect: 'Titipan "${fund.title}" kembali tercatat belum diteruskan.',
        change: () => _entrustedFunds = [
          for (final f in _entrustedFunds) f.id == fund.id ? before : f,
        ],
        cloud: (cloud) => cloud.saveEntrustedFund(before),
      );
    }
    return null;
  }

  /// Yang ikut berubah kalau [tx] dihapus, selain saldo dompetnya.
  String? effectOfDeleting(TransactionModel tx) => _undoOf(tx)?.effect;

  Future<void> deleteTransaction(String txId) async {
    final idx = _transactions.indexWhere((t) => t.id == txId);
    if (idx == -1) return;
    final tx = _transactions[idx];

    final undo = _balanceShifts(tx).map((id, delta) => MapEntry(id, -delta));
    final linked = _undoOf(tx);
    await _save(
      () {
        _transactions = _transactions.where((t) => t.id != txId).toList();
        _applyShifts(undo);
        linked?.change();
      },
      (cloud) {
        cloud.removeTransaction(txId);
        undo.forEach(cloud.shiftBalance);
        linked?.cloud(cloud);
      },
    );
    for (final side in [tx.walletId, ?tx.destinationWalletId]) {
      if (_shared?.owns(side) ?? false) await _shared!.removeEntry(side, txId);
    }
  }

  // =========================================================================
  // Multi-Wallets
  // =========================================================================

  /// Dompet bawaan yang belum pernah disentuh tidak ikut tampil begitu ada
  /// dompet pilihan sendiri.
  List<WalletModel> _withoutUnusedStarters(List<WalletModel> wallets) =>
      StarterWallets.hideUnused(
        wallets,
        transactions: _transactions,
        entrustedFunds: _entrustedFunds,
      );

  Future<WalletModel> addWallet({
    required String name,
    required WalletType type,
    required String accountSuffix,

    /// Null kalau pemiliknya belum tahu isinya.
    required double? initialBalance,
    required WalletCardTheme theme,
  }) async {
    final wallet = WalletModel(
      id: _uuid.v4(),
      name: name.trim(),
      type: type,
      accountSuffix: accountSuffix.trim().isEmpty
          ? WalletModel.noSuffix
          : accountSuffix.trim(),
      balance: initialBalance ?? 0,
      isBalanceKnown: initialBalance != null,
      theme: theme,
      sortOrder: _wallets.length,
    );

    await _save(
      () => _wallets = _withoutUnusedStarters([..._wallets, wallet]),
      (cloud) => cloud.saveWallet(wallet),
    );
    return wallet;
  }

  Future<void> toggleWalletFreeze(String walletId) async {
    final idx = _wallets.indexWhere((w) => w.id == walletId);
    if (idx == -1) return;
    final updated = _wallets[idx].copyWith(isFrozen: !_wallets[idx].isFrozen);
    await _save(
      () => _wallets = [..._wallets]..[idx] = updated,
      (cloud) => cloud.updateWallet(walletId, {'isFrozen': updated.isFrozen}),
    );
  }

  Future<void> toggleWalletActive(String walletId, bool value) async {
    final idx = _wallets.indexWhere((w) => w.id == walletId);
    if (idx == -1) return;
    final updated = _wallets[idx].copyWith(isActive: value);
    await _save(
      () => _wallets = [..._wallets]..[idx] = updated,
      (cloud) => cloud.updateWallet(walletId, {'isActive': value}),
    );
  }

  /// Membuat beberapa dompet dalam satu kiriman: semuanya jadi, atau tidak ada
  /// yang jadi. Saldo awalnya bukan catatan, jadi tidak terhitung pemasukan.
  ///
  /// Dompet yang ID-nya sudah ada dilewati. Tombol yang tertekan dua kali atau
  /// pengaturan yang diulang karena itu tidak menggandakan maupun menimpa.
  Future<void> createWallets(List<WalletModel> wallets) async {
    final existing = {for (final w in _wallets) w.id};
    final fresh = [
      for (final w in wallets)
        if (existing.add(w.id)) w,
    ];
    if (fresh.isEmpty) return;
    final ordered = [
      for (final (i, w) in fresh.indexed)
        w.copyWith(sortOrder: _wallets.length + i),
    ];
    await _save(
      () => _wallets = _withoutUnusedStarters([..._wallets, ...ordered]),
      (cloud) => ordered.forEach(cloud.saveWallet),
    );
  }

  Future<void> updateWalletBalance(String walletId, double newBalance) =>
      setWalletBalances({walletId: newBalance});

  /// Menyamakan saldo beberapa dompet sekaligus dengan isi aslinya.
  Future<void> setWalletBalances(Map<String, double> balances) async {
    final updated = {
      for (final w in _wallets)
        if (balances[w.id] case final balance?)
          w.id: w.copyWith(balance: balance, isBalanceKnown: true),
    };
    if (updated.isEmpty) return;
    final wasUnfilled = {
      for (final w in _wallets)
        if (!w.isBalanceKnown) w.id,
    };
    await _save(
      () => _wallets = [for (final w in _wallets) updated[w.id] ?? w],
      (cloud) {
        for (final w in updated.values) {
          cloud.updateWallet(w.id, {
            'balance': w.balance,
            if (wasUnfilled.contains(w.id)) 'accountSuffix': w.storedSuffix,
          });
        }
      },
    );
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

    await _save(
      () => _savingsGoals = [goal, ..._savingsGoals],
      (cloud) => cloud.saveSavingsGoal(goal),
    );
    ProductAnalytics.instance.log(ProductEvent.savingGoalCreated());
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

    await _save(
      () => _savingsGoals = [..._savingsGoals]..[idx] = updated,
      (cloud) => cloud.saveSavingsGoal(updated),
    );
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
    await addTransaction(
      id: contribution.id,
      walletId: walletId,
      title: 'Tabungan: ${goal.title}',
      merchant: 'Target Tabungan',
      categoryId: 'savings_out',
      type: TransactionType.savings,
      amount: amount,
      note: note ?? 'Setoran ke ${goal.title}',
      together: (
        change: () => _savingsGoals = [..._savingsGoals]..[idx] = updatedGoal,
        cloud: (cloud) => cloud.addContribution(contribution),
      ),
    );
  }

  Future<void> deleteSavingsGoal(String goalId) async {
    final goal = _savingsGoals.where((g) => g.id == goalId).firstOrNull;
    if (goal == null) return;
    if (goal.contributions.length > 350) {
      final before = _current;
      final revision = ++_revision;
      _savingsGoals = _savingsGoals.where((g) => g.id != goalId).toList();
      notifyListeners();
      await _repository.saveLocalSnapshot(_current);
      try {
        await _repository.deleteSavingsGoalChunked(goal);
      } catch (_) {
        if (revision == _revision) {
          _show(before);
          await _repository.saveLocalSnapshot(before);
          notifyListeners();
        } else {
          await initialize();
        }
        rethrow;
      }
      return;
    }
    await _save(
      () => _savingsGoals = _savingsGoals.where((g) => g.id != goalId).toList(),
      (cloud) => cloud.removeSavingsGoal(goal),
    );
  }

  // =========================================================================
  // Monthly Budgets
  // =========================================================================

  Future<void> upsertBudget({
    required String categoryId,
    required double limitAmount,
    double warningThreshold = 0.80,
  }) async {
    final active = currentMonthBudgets
        .where((b) => b.categoryId == categoryId)
        .firstOrNull;
    final model = active == null
        ? BudgetModel(
            id: _uuid.v4(),
            categoryId: categoryId,
            monthKey: currentMonthKey,
            limitAmount: limitAmount,
            warningThreshold: warningThreshold,
          )
        : _ownedThisMonth(active).copyWith(
            limitAmount: limitAmount,
            warningThreshold: warningThreshold,
          );

    await _save(
      () => _budgets = _withBudgets([model]),
      (cloud) => cloud.saveBudget(model),
    );
    ProductAnalytics.instance.log(ProductEvent.budgetCreated());
  }

  /// [active] dari [currentMonthBudgets] yang siap diubah. Yang masih
  /// diteruskan dari bulan sebelumnya mendapat ID baru, supaya batas bulan
  /// lama tidak ikut berubah.
  BudgetModel _ownedThisMonth(BudgetModel active) =>
      _budgets.any((b) => b.id == active.id && b.monthKey == active.monthKey)
      ? active
      : active.copyWith(id: _uuid.v4());

  /// Isi [_budgets] setelah [saved] ditambahkan atau diganti.
  List<BudgetModel> _withBudgets(Iterable<BudgetModel> saved) => {
    for (final b in [..._budgets, ...saved]) b.id: b,
  }.values.toList();

  /// Menghapus budget satu kategori, termasuk batas bulan-bulan sebelumnya.
  /// Kalau yang lama disisakan, batasnya langsung diteruskan lagi ke bulan ini.
  Future<void> deleteBudget(String budgetId) async {
    final categoryId = _budgets
        .where((b) => b.id == budgetId)
        .firstOrNull
        ?.categoryId;
    if (categoryId == null) return;
    final removedIds = [
      for (final b in _budgets)
        if (b.categoryId == categoryId) b.id,
    ];
    await _save(
      () =>
          _budgets = _budgets.where((b) => b.categoryId != categoryId).toList(),
      (cloud) => removedIds.forEach(cloud.removeBudget),
    );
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

    await _save(
      () =>
          _billsDebts = [..._billsDebts, item]
            ..sort((a, b) => a.dueDate.compareTo(b.dueDate)),
      (cloud) => cloud.saveBillDebt(item),
    );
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
    final payNow = (customAmount ?? item.remainingAmount).clamp(
      0.0,
      item.remainingAmount,
    );
    if (payNow <= 0) return;

    final updated = item.withPayment(payNow);
    final txType = item.kind == BillDebtKind.receivable
        ? TransactionType.income
        : TransactionType.expense;

    await addTransaction(
      id: PaymentLink.paymentId(item.id, _uuid.v4()),
      walletId: walletId,
      title: item.kind == BillDebtKind.receivable
          ? 'Pelunasan Piutang: ${item.title}'
          : 'Bayar: ${item.title}',
      merchant: item.counterparty,
      categoryId: item.categoryId,
      type: txType,
      amount: payNow,
      note: 'Pembayaran ${item.kind.label} (${item.counterparty})',
      together: (
        change: () => _billsDebts = [..._billsDebts]..[idx] = updated,
        cloud: (cloud) => cloud.saveBillDebt(updated),
      ),
    );
  }

  Future<void> deleteBillDebt(String id) async {
    await _save(
      () => _billsDebts = _billsDebts.where((b) => b.id != id).toList(),
      (cloud) => cloud.removeBillDebt(id),
    );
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

    void change() => _entrustedFunds = [fund, ..._entrustedFunds];
    void cloud(CloudChanges changes) => changes.saveEntrustedFund(fund);

    if (addToWalletBalance) {
      await addTransaction(
        id: fund.id,
        walletId: walletId,
        title: 'Titipan: ${fund.title}',
        merchant: fund.ownerName,
        categoryId: 'other_income',
        type: TransactionType.income,
        amount: amount,
        isEntrusted: true,
        note:
            note ??
            'Dana titipan (${purpose.label}) — tidak dihitung saldo bebas',
        together: (change: change, cloud: cloud),
      );
    } else {
      await _save(change, cloud);
    }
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
    final releaseNow = (customAmount ?? fund.remainingAmount).clamp(
      0.0,
      fund.remainingAmount,
    );
    if (releaseNow <= 0) return;

    final newReleased = fund.releasedAmount + releaseNow;
    final settled = newReleased >= fund.amount;
    final updated = fund.copyWith(
      releasedAmount: settled ? fund.amount : newReleased,
      isSettled: settled,
    );
    void change() => _entrustedFunds = [..._entrustedFunds]..[idx] = updated;
    void cloud(CloudChanges changes) => changes.saveEntrustedFund(updated);

    if (deductWalletBalance) {
      await addTransaction(
        id: PaymentLink.paymentId(fund.id, _uuid.v4()),
        walletId: fund.walletId,
        title: 'Bayar Titipan: ${fund.title}',
        merchant: fund.ownerName,
        categoryId: 'other_expense',
        type: TransactionType.expense,
        amount: releaseNow,
        isEntrusted: true,
        note: note ?? 'Pencairan dana titipan (${fund.ownerName})',
        together: (change: change, cloud: cloud),
      );
    } else {
      await _save(change, cloud);
    }
  }

  Future<void> deleteEntrustedFund(String id) async {
    await _save(
      () => _entrustedFunds = _entrustedFunds.where((f) => f.id != id).toList(),
      (cloud) => cloud.removeEntrustedFund(id),
    );
  }

  // =========================================================================
  // Coba Dulu & Wishlist ↔ Nabung (Saved Purchase Simulations)
  // =========================================================================

  /// Tag internal untuk menghubungkan `PlannedPurchaseModel` (Wishlist) ke
  /// `SavingsGoalModel` lewat field `note` tanpa mengubah skema Firestore Rules.
  static String wishlistLinkTag(String wishlistId) => '[wishlist:$wishlistId]';

  static ({String iconKey, String colorHex}) _goalVisualForCategory(
    String categoryId,
  ) {
    switch (categoryId) {
      case 'shopping':
      case 'electronics':
      case 'gadget':
        return (iconKey: 'laptop', colorHex: '#41CAFA');
      case 'travel':
      case 'transport':
        return (iconKey: 'flight', colorHex: '#3DBE8B');
      case 'education':
        return (iconKey: 'education', colorHex: '#6B4CC4');
      case 'bills':
      case 'housing':
        return (iconKey: 'home', colorHex: '#E07843');
      case 'health':
        return (iconKey: 'shield', colorHex: '#3DBE8B');
      default:
        return (iconKey: 'savings', colorHex: '#FFC546');
    }
  }

  /// Menemukan target tabungan yang terhubung ke wishlist [item] bila ada.
  SavingsGoalModel? linkedSavingsGoalFor(PlannedPurchaseModel item) {
    final tag = wishlistLinkTag(item.id);
    for (final goal in _savingsGoals) {
      if (goal.note?.contains(tag) ?? false) return goal;
    }
    final normalizedTitle = item.title.trim().toLowerCase();
    if (normalizedTitle.isEmpty) return null;
    for (final goal in _savingsGoals) {
      if (goal.title.trim().toLowerCase() == normalizedTitle) return goal;
    }
    return null;
  }

  /// Mengubah satu item Wishlist menjadi Target Tabungan yang terhubung
  /// (idempoten: mengembalikan target yang sudah terhubung bila sudah ada).
  Future<SavingsGoalModel> startSavingForWishlist(
    PlannedPurchaseModel item,
  ) async {
    final existing = linkedSavingsGoalFor(item);
    if (existing != null) return existing;

    final targetAmount =
        (item.alternativePrice != null && item.alternativePrice! > 0)
        ? item.alternativePrice!
        : item.price;
    final visual = _goalVisualForCategory(item.categoryId);
    return addSavingsGoal(
      title: item.title,
      targetAmount: targetAmount > 0 ? targetAmount : 100000,
      deadline: item.reviewDate,
      colorHex: visual.colorHex,
      iconKey: visual.iconKey,
      note: 'Wishlist • ${wishlistLinkTag(item.id)}',
    );
  }

  /// Menyimpan simulasi Coba Dulu sebagai Wishlist sekaligus langsung membuat
  /// Target Tabungan yang terhubung agar pengguna bisa mulai menyisihkan dana.
  Future<({PlannedPurchaseModel wishlist, SavingsGoalModel goal})>
  saveWishlistAndStartSaving({
    required String title,
    required String categoryId,
    required double price,
    double? alternativePrice,
    required DateTime reviewDate,
    String? note,
  }) async {
    final wishlist = await savePlannedPurchase(
      title: title,
      categoryId: categoryId,
      price: price,
      alternativePrice: alternativePrice,
      reviewDate: reviewDate,
      note: note ?? 'Wishlist Coba Dulu · sedang ditabung',
    );
    final goal = await startSavingForWishlist(wishlist);
    return (wishlist: wishlist, goal: goal);
  }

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
      alternativePrice: (alternativePrice != null && alternativePrice > 0)
          ? alternativePrice
          : null,
      reviewDate: reviewDate,
      status: PlannedPurchaseStatus.saved,
      note: note,
      createdAt: DateTime.now(),
    );

    await _save(
      () => _plannedPurchases = [item, ..._plannedPurchases],
      (cloud) => cloud.savePlannedPurchase(item),
    );
    ProductAnalytics.instance.log(ProductEvent.wishlistCreated());
    return item;
  }

  Future<void> markPlannedPurchaseStatus(
    String id,
    PlannedPurchaseStatus status,
  ) async {
    final idx = _plannedPurchases.indexWhere((p) => p.id == id);
    if (idx == -1) return;
    final updated = _plannedPurchases[idx].copyWith(status: status);
    await _save(
      () => _plannedPurchases = [..._plannedPurchases]..[idx] = updated,
      (cloud) => cloud.savePlannedPurchase(updated),
    );
  }

  Future<void> deletePlannedPurchase(String id) async {
    await _save(
      () => _plannedPurchases = _plannedPurchases
          .where((p) => p.id != id)
          .toList(),
      (cloud) => cloud.removePlannedPurchase(id),
    );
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

    final trimmed = <BudgetModel>[];
    for (final active in currentMonthBudgets) {
      final trim = budgetTrimById[active.id] ?? 0;
      if (trim <= 0) continue;
      final spent = currentMonthSpendByCategory[active.categoryId] ?? 0;
      final minAllowed = spent > 10000 ? spent : 10000.0;
      final nextLimit = (active.limitAmount - trim).clamp(
        minAllowed,
        active.limitAmount,
      );
      if (nextLimit < active.limitAmount) {
        trimmed.add(_ownedThisMonth(active).copyWith(limitAmount: nextLimit));
      }
    }
    if (trimmed.isEmpty) return notifyListeners();

    await _save(
      () => _budgets = _withBudgets(trimmed),
      (cloud) => trimmed.forEach(cloud.saveBudget),
    );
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

  Future<ExportResult> exportToCsv({bool shareFile = true}) async {
    await ensureAllTransactionsLoaded();
    return ReportExporter.exportCsv(
      transactions: _transactions,
      walletsById: walletsById,
      shareFile: shareFile,
    );
  }

  Future<ExportResult> exportToExcel({bool shareFile = true}) async {
    await ensureAllTransactionsLoaded();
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
    _revision++;
    _hasInitializedOnce = false;
    _isOfflineDetected = false;
    _pendingSyncCount = 0;
    _pendingScannerDraft = null;
    _guestNotes = null;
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

GuestNotes? _guestNotes;
