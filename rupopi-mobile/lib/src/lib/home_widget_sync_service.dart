import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../components/providers/finance_provider.dart';
import '../data/home_widget_snapshot.dart';
import 'finance_planner_engine.dart';

/// Platform bridge abstraction for `home_widget` so unit and widget tests can
/// verify cross-platform widget data sync and deep-link handling cleanly.
abstract class HomeWidgetBridge {
  Future<void> setAppGroupId(String groupId);

  Future<void> saveData(String key, Object value);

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

  final HomeWidgetBridge _bridge;
  final DateTime Function() _clock;

  bool _initialized = false;
  bool _hideBalanceOnWidget = false;
  String? _lastFingerprint;
  HomeWidgetSnapshot? _lastSnapshot;

  bool get hideBalanceOnWidget => _hideBalanceOnWidget;
  HomeWidgetSnapshot? get lastSnapshot => _lastSnapshot;

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      await _bridge.setAppGroupId(HomeWidgetSnapshot.appGroupId);
      final prefs = await SharedPreferences.getInstance();
      _hideBalanceOnWidget = prefs.getBool(_hideBalancePrefKey) ?? false;
    } catch (_) {
      // Keep safe defaults in tests or unsupported desktop platforms.
    }
    _initialized = true;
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
    if (!_initialized) {
      await initialize();
    }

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
      now: _clock(),
    );

    if (!force && snapshot.contentFingerprint == _lastFingerprint) {
      return _lastSnapshot;
    }

    await _publish(snapshot);
    return snapshot;
  }

  /// Mengosongkan widget setelah keluar akun, supaya saldo dan tagihannya tidak
  /// tertinggal di layar utama.
  Future<void> clear() async {
    final now = _clock();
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
    );
  }

  Future<void> _publish(HomeWidgetSnapshot snapshot) async {
    _lastFingerprint = snapshot.contentFingerprint;
    _lastSnapshot = snapshot;

    try {
      final entries = snapshot.toStorageMap();
      for (final entry in entries.entries) {
        await _bridge.saveData(entry.key, entry.value);
      }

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
