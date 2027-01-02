import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../components/providers/finance_provider.dart';
import '../data/home_widget_snapshot.dart';
import '../data/quick_log.dart';
import '../data/transaction_model.dart';
import '../data/wallet_model.dart';
import 'finance_planner_engine.dart';
import 'product_analytics.dart';

/// Platform bridge abstraction for `home_widget` so unit and widget tests can
/// verify cross-platform widget data sync and deep-link handling cleanly.
abstract class HomeWidgetBridge {
  Future<void> setAppGroupId(String groupId);

  Future<void> saveData(String key, Object value);

  /// Teks yang ditulis aplikasi atau widget. Null kalau belum ada.
  Future<String?> readData(String key);

  Future<void> updateWidget({
    required String androidName,
    required String iOSName,
  });

  Future<Uri?> initiallyLaunchedFromHomeWidget();

  Stream<Uri?> get widgetClicked;

  Future<bool> isRequestPinSupported();

  Future<void> requestPinWidget({required String androidName});
}

class PluginHomeWidgetBridge implements HomeWidgetBridge {
  const PluginHomeWidgetBridge();

  bool get _isMobile => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  @override
  Future<void> setAppGroupId(String groupId) async {
    if (!kIsWeb && Platform.isIOS) {
      await HomeWidget.setAppGroupId(groupId);
    }
  }

  @override
  Future<void> saveData(String key, Object value) async {
    if (!_isMobile) return;
    await HomeWidget.saveWidgetData<Object>(key, value);
  }

  @override
  Future<String?> readData(String key) async {
    if (!_isMobile) return null;
    return HomeWidget.getWidgetData<String>(key);
  }

  @override
  Future<void> updateWidget({
    required String androidName,
    required String iOSName,
  }) async {
    if (!_isMobile) return;
    await HomeWidget.updateWidget(
      androidName: androidName,
      iOSName: iOSName,
    );
  }

  @override
  Future<Uri?> initiallyLaunchedFromHomeWidget() async {
    if (!_isMobile) return null;
    return HomeWidget.initiallyLaunchedFromHomeWidget();
  }

  @override
  Stream<Uri?> get widgetClicked =>
      _isMobile ? HomeWidget.widgetClicked : const Stream<Uri?>.empty();

  @override
  Future<bool> isRequestPinSupported() async {
    if (kIsWeb || !Platform.isAndroid) return false;
    return (await HomeWidget.isRequestPinWidgetSupported()) ?? false;
  }

  @override
  Future<void> requestPinWidget({required String androidName}) async {
    if (kIsWeb || !Platform.isAndroid) return;
    await HomeWidget.requestPinWidget(androidName: androidName);
  }
}

/// Synchronizes Rupopi's live finance state to Android AppWidgets and iOS
/// WidgetKit extensions, manages widget balance-privacy preference, and
/// surfaces deep-link clicks back to [AppShell].
class HomeWidgetSyncService {
  HomeWidgetSyncService({
    HomeWidgetBridge? bridge,
    DateTime Function()? clock,
  }) : _bridge = bridge ?? const PluginHomeWidgetBridge(),
       _clock = clock ?? DateTime.now;

  static final HomeWidgetSyncService instance = HomeWidgetSyncService();

  static const _hideBalancePrefKey = 'rupopi_home_widget_hide_balance_v1';
  static const _darkThemePrefKey = 'rupopi_home_widget_dark_theme_v1';
  static const _nativeDarkThemeKey = 'rupopi_widget_dark_theme';

  final HomeWidgetBridge _bridge;
  final DateTime Function() _clock;

  bool _initialized = false;
  bool _hideBalanceOnWidget = false;
  bool _darkThemeOnWidget = true;
  String? _lastFingerprint;
  String? _lastQuickLog;

  /// Lihat [QuickLogState.done].
  Set<String> _quickLogsDone = {};
  bool _isTakingQuickLogs = false;
  HomeWidgetSnapshot? _lastSnapshot;

  bool get hideBalanceOnWidget => _hideBalanceOnWidget;
  bool get darkThemeOnWidget => _darkThemeOnWidget;
  HomeWidgetSnapshot? get lastSnapshot => _lastSnapshot;

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      await _bridge.setAppGroupId(HomeWidgetSnapshot.appGroupId);
      final prefs = await SharedPreferences.getInstance();
      _hideBalanceOnWidget = prefs.getBool(_hideBalancePrefKey) ?? false;
      _darkThemeOnWidget = prefs.getBool(_darkThemePrefKey) ?? true;
      final done = QuickLogState.decodeDone(
        await _bridge.readData(QuickLogState.stateKey),
      );
      // Panggilan lain bisa selesai lebih dulu dan sudah menambah tandanya.
      if (!_initialized) _quickLogsDone = done;
    } catch (_) {
      // Keep safe defaults in tests or unsupported desktop platforms.
    }
    _initialized = true;
  }

  Future<void> setDarkThemeOnWidget(
    bool isDark, {
    FinanceProvider? finance,
    String? userName,
  }) async {
    _darkThemeOnWidget = isDark;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_darkThemePrefKey, isDark);
      await _bridge.saveData(_nativeDarkThemeKey, isDark);
    } catch (_) {}

    if (finance != null) {
      await syncFromFinance(
        finance,
        userName: userName ?? _lastSnapshot?.userName ?? 'Kamu',
        force: true,
      );
    }
  }

  Future<void> setHideBalanceOnWidget(
    bool hide, {
    FinanceProvider? finance,
    String? userName,
  }) async {
    _hideBalanceOnWidget = hide;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_hideBalancePrefKey, hide);
    } catch (_) {}

    if (finance != null) {
      await syncFromFinance(
        finance,
        userName: userName ?? _lastSnapshot?.userName ?? 'Kamu',
        force: true,
      );
    }
  }

  Future<HomeWidgetSnapshot?> syncFromFinance(
    FinanceProvider finance, {
    required String userName,
    bool force = false,
  }) async {
    if (finance.isLoading) return _lastSnapshot;
    await initialize();

    final now = _clock();
    final snapshot = HomeWidgetSnapshot.fromFinance(
      userName: userName,
      totalBalance: finance.totalBalance,
      safeToSpend: finance.safeToSpendSummary.safeToSpend,
      isIncomplete: finance.safeToSpendSummary.isIncomplete,
      hasNoBalance: finance.safeToSpendSummary.hasNoBalance,
      monthlyExpense: finance.currentMonthExpense,
      monthlyVoucherSavings: finance.currentMonthVoucherSavings,
      hideBalance: _hideBalanceOnWidget || finance.isTotalWalletBalanceHidden,
      streak: finance.loggingStreak,
      savingsGoals: finance.savingsGoals,
      billsDebts: finance.billsDebts,
      currentMonthBudgets: finance.currentMonthBudgets,
      spendByCategory: finance.currentMonthSpendByCategory,
      transactions: finance.transactions,
      now: now,
    );
    final quickLog = quickLogState(finance).encode();

    if (!force &&
        snapshot.contentFingerprint == _lastFingerprint &&
        quickLog == _lastQuickLog) {
      return _lastSnapshot;
    }

    await _publish(snapshot, quickLog);
    return snapshot;
  }

  /// Isi widget Catat Cepat dari catatan yang sekarang.
  QuickLogState quickLogState(FinanceProvider finance) => QuickLogState.from(
    transactions: finance.transactions,
    voice: QuickVoiceContext(
      wallets: [
        for (final w in finance.activeWallets)
          if (!w.isFrozen) w,
      ],
      habits: finance.spokenHabits,
    ),
    done: _quickLogsDone,
    now: _clock(),
  );

  /// Memindahkan yang dicatat lewat widget Catat Cepat ke catatan. Hasilnya
  /// jumlah catatan yang baru masuk.
  ///
  /// Antreannya hanya ditulis widget, dan di sini hanya ditandai sudah
  /// diambil, jadi sentuhan di tengah proses ini tidak tertimpa. ID catatannya
  /// dibuat widget, jadi antrean yang sama tidak tercatat dua kali.
  Future<int> takeQuickLogs(
    FinanceProvider finance, {
    required String userName,
  }) async {
    if (_isTakingQuickLogs || finance.isLoading || finance.loadFailed) return 0;
    _isTakingQuickLogs = true;
    var taken = 0;
    try {
      await initialize();
      final queue = QuickLogEntry.decodeQueue(
        await _bridge.readData(QuickLogState.queueKey),
      );
      _quickLogsDone = _quickLogsDone.intersection({
        for (final entry in queue) entry.id,
      });
      for (final entry in queue) {
        if (_quickLogsDone.contains(entry.id)) continue;
        if (!finance.transactions.any((t) => t.id == entry.id)) {
          final wallet = _walletFor(entry, finance);
          if (wallet == null) break;
          final target = finance.wallets
              .where((w) => w.id == entry.destinationWalletId)
              .firstOrNull;
          // Dompet tujuannya bisa sudah dihapus sejak dicatat. Uangnya tetap
          // keluar dari dompet asal, jadi dicatat sebagai pengeluaran.
          final isLostTransfer =
              entry.type == TransactionType.transfer &&
              (target == null || target.id == wallet.id);
          await finance.addTransaction(
            id: entry.id,
            walletId: wallet.id,
            destinationWalletId: isLostTransfer ? null : target?.id,
            title: entry.title,
            categoryId: entry.categoryId,
            type: isLostTransfer ? TransactionType.expense : entry.type,
            amount: entry.amount,
            discountAmount: entry.discountAmount,
            occurredAt: entry.at,
            recordingMethod: RecordingMethod.quickWidget,
            note: entry.note,
          );
          ProductAnalytics.instance.log(ProductEvent.homeWidgetUsed());
          taken++;
        }
        _quickLogsDone.add(entry.id);
      }
    } catch (_) {
      // Yang belum masuk tetap mengantre dan dicoba lagi nanti.
    } finally {
      _isTakingQuickLogs = false;
    }
    await syncFromFinance(finance, userName: userName);
    return taken;
  }

  /// Dompet yang dipilih saat dicatat, atau dompet aktif pertama kalau yang itu
  /// sudah tidak ada.
  WalletModel? _walletFor(QuickLogEntry entry, FinanceProvider finance) =>
      finance.wallets.where((w) => w.id == entry.walletId).firstOrNull ??
      finance.activeWallets.firstOrNull ??
      finance.wallets.firstOrNull;

  /// Mengosongkan widget setelah keluar akun, supaya saldo dan tagihannya tidak
  /// tertinggal di layar utama.
  Future<void> clear() async {
    final now = _clock();
    _quickLogsDone = {};
    try {
      await _bridge.saveData(QuickLogState.queueKey, '[]');
    } catch (_) {}
    await _publish(
      HomeWidgetSnapshot.fromFinance(
        userName: '',
        totalBalance: 0,
        safeToSpend: 0,
        monthlyExpense: 0,
        hideBalance: _hideBalanceOnWidget,
        streak: FinancePlannerEngine.computeLoggingStreak(
          transactions: const [],
          now: now,
        ),
        savingsGoals: const [],
        billsDebts: const [],
        now: now,
      ),
      QuickLogState.from(
        transactions: const [],
        voice: const QuickVoiceContext(),
        done: const {},
        now: now,
      ).encode(),
    );
  }

  Future<void> _publish(HomeWidgetSnapshot snapshot, String quickLog) async {
    _lastFingerprint = snapshot.contentFingerprint;
    _lastQuickLog = quickLog;
    _lastSnapshot = snapshot;

    try {
      final entries = snapshot.toStorageMap();
      for (final entry in entries.entries) {
        await _bridge.saveData(entry.key, entry.value);
      }
      await _bridge.saveData(QuickLogState.stateKey, quickLog);

      await Future.wait<void>([
        _bridge.updateWidget(
          androidName: HomeWidgetSnapshot.streakWidgetAndroidName,
          iOSName: HomeWidgetSnapshot.streakWidgetIosKind,
        ),
        _bridge.updateWidget(
          androidName: HomeWidgetSnapshot.streakWideWidgetAndroidName,
          iOSName: HomeWidgetSnapshot.streakWidgetIosKind,
        ),
        _bridge.updateWidget(
          androidName: HomeWidgetSnapshot.quickSummaryWidgetAndroidName,
          iOSName: HomeWidgetSnapshot.quickSummaryWidgetIosKind,
        ),
        _bridge.updateWidget(
          androidName: HomeWidgetSnapshot.goalsBillsWidgetAndroidName,
          iOSName: HomeWidgetSnapshot.goalsBillsWidgetIosKind,
        ),
        // Belum ada di iPhone, jadi di sana hanya memuat ulang yang sudah ada.
        _bridge.updateWidget(
          androidName: HomeWidgetSnapshot.quickLogWidgetAndroidName,
          iOSName: HomeWidgetSnapshot.quickSummaryWidgetIosKind,
        ),
      ]);
    } catch (_) {
      // Non-fatal in widget tests or when widgets are not yet pinned.
    }
  }

  Future<HomeWidgetAction?> getInitialLaunchAction() async {
    try {
      final uri = await _bridge.initiallyLaunchedFromHomeWidget();
      return HomeWidgetActionX.fromUri(uri);
    } catch (_) {
      return null;
    }
  }

  Stream<HomeWidgetAction> get actionClicks => _bridge.widgetClicked
      .map(HomeWidgetActionX.fromUri)
      .where((action) => action != null)
      .cast<HomeWidgetAction>();

  Future<bool> supportsAndroidPinning() async {
    try {
      return await _bridge.isRequestPinSupported();
    } catch (_) {
      return false;
    }
  }

  Future<void> requestPinAndroidWidget(String androidName) async {
    try {
      await _bridge.requestPinWidget(androidName: androidName);
    } catch (_) {}
  }
}
