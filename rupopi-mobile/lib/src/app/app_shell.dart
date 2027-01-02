import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/back_navigation_controller.dart';
import 'package:sakuflow/src/lib/home_widget_sync_service.dart';

import '../components/atoms/saku_toast.dart';
import '../components/molecules/rupi_loading_view.dart';
import '../components/organisms/floating_nav_dock.dart';
import '../components/organisms/streak_detail_page.dart';
import '../components/organisms/transaction_calculator_page.dart';
import '../components/organisms/voice_expense_page.dart';
import '../components/providers/index.dart';
import '../components/templates/index.dart';
import '../data/home_widget_snapshot.dart';
import '../data/notification_model.dart';
import '../data/transaction_model.dart';
import 'account_page.dart';
import 'app_lock_pin_page.dart';
import 'guest_notes_prompt.dart';
import 'home_page.dart';
import 'insight_page.dart';
import 'planning_page.dart';
import 'scanner_page.dart';
import 'wallets_page.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  static const int _maxHistoryLength = 24;

  int _tabIndex = 0;
  final Set<int> _visitedTabs = <int>{0};
  PlanningTab _planningInitialTab = PlanningTab.savings;
  final List<int> _tabHistory = <int>[];
  final BackInterceptController _childBackController =
      BackInterceptController();
  DateTime? _lastExitAttempt;
  Timer? _syncDebounce;
  FinanceProvider? _financeRef;
  NotificationProvider? _notificationRef;
  AuthProvider? _authRef;
  BetaAccessProvider? _betaRef;
  SharedWalletProvider? _sharedRef;
  AppLockProvider? _lockRef;
  StreamSubscription<HomeWidgetAction>? _widgetClickSub;

  /// Selama aplikasinya tertutup, mungkin ada yang dicatat dari widget.
  bool _hasQuickLogsToCheck = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final finance = context.read<FinanceProvider>();
      final notifications = context.read<NotificationProvider>();
      final auth = context.read<AuthProvider>();
      _financeRef = finance;
      _notificationRef = notifications;
      _authRef = auth;
      _lockRef = context.read<AppLockProvider?>();
      if (_lockRef?.takeNeedsNewPin() ?? false) {
        unawaited(AppLockPinPage.create(context));
      }

      _sharedRef = context.read<SharedWalletProvider?>();
      _betaRef = context.read<BetaAccessProvider?>();
      _sharedRef?.reconnectIfNeeded();
      _handleProfileChanged();
      auth.addListener(_handleProfileChanged);
      finance.addListener(_handleFinanceChanged);
      notifications.addListener(_handleNotificationTap);
      _widgetClickSub = HomeWidgetSyncService.instance.actionClicks.listen(
        _dispatchHomeWidgetAction,
      );

      unawaited(_bootstrapProviders(finance, notifications, auth));
    });
  }

  Future<void> _bootstrapProviders(
    FinanceProvider finance,
    NotificationProvider notifications,
    AuthProvider auth,
  ) async {
    await finance.initialize();
    if (!mounted || finance.loadFailed) return;
    final cycleDay = auth.allowanceCycleDay;
    if (cycleDay != null) await finance.adoptAllowanceCycleDay(cycleDay);
    if (!mounted) return;
    // Sinkronisasi widget dan penyiapan notifikasi dijalankan paralel agar
    // pembukaan awal terasa lebih ringan dan cepat.
    await Future.wait<void>([
      () async {
        await HomeWidgetSyncService.instance.initialize();
        if (!mounted) return;
        await HomeWidgetSyncService.instance.syncFromFinance(
          finance,
          userName: auth.displayName,
          force: true,
        );
      }(),
      () async {
        await notifications.initialize(
          scopeKey: auth.user?.uid ?? 'guest_demo',
          allowanceCycleDay: auth.profile?.allowanceCycleDay ?? 1,
          requestPermissionOnInit: true,
        );
        if (!mounted) return;
        await notifications.syncWithFinance(
          finance,
          allowanceCycleDay: auth.profile?.allowanceCycleDay ?? 1,
          forceReschedule: true,
          emitInstantBudgetAlerts: false,
        );
      }(),
    ]);
    if (!mounted) return;
    _handleNotificationTap();
    final initialWidgetAction = await HomeWidgetSyncService.instance
        .getInitialLaunchAction();
    if (initialWidgetAction != null && mounted) {
      _dispatchHomeWidgetAction(initialWidgetAction);
      return;
    }
    final uid = auth.user?.uid;
    if (uid == null || !mounted) return;
    _runWhenUnlocked(() {
      if (mounted) unawaited(GuestNotesPrompt.askOnce(context, uid));
    });
  }

  void _handleProfileChanged() {
    final auth = _authRef;
    if (auth == null || !auth.isSignedInCloud) return;
    _sharedRef?.setMe(name: auth.displayName, photoUrl: auth.remotePhotoUrl);
  }

  Future<void> _takeQuickLogs() async {
    final finance = _financeRef;
    if (!_hasQuickLogsToCheck ||
        finance == null ||
        finance.isLoading ||
        finance.loadFailed) {
      return;
    }
    _hasQuickLogsToCheck = false;
    final taken = await HomeWidgetSyncService.instance.takeQuickLogs(
      finance,
      userName: _authRef?.displayName ?? 'Kamu',
    );
    if (taken == 0 || !mounted) return;
    _runWhenUnlocked(() {
      if (!mounted) return;
      SakuToast.show(
        context,
        title: '$taken catatan dari widget sudah masuk',
        subtitle: 'Cek di Riwayat kalau ada yang perlu dihapus',
      );
    });
  }

  void _handleFinanceChanged() {
    final finance = _financeRef;
    if (finance == null || finance.isLoading || finance.loadFailed) return;
    unawaited(_takeQuickLogs());
    final notice = finance.takeNotice();
    if (notice != null && mounted) {
      SakuToast.warning(
        context,
        title: 'Ada yang belum tersimpan',
        subtitle: notice,
      );
    }
    // Gabungkan pembaruan cepat berturut-turut agar plugin widget & jadwal
    // notifikasi tidak dipanggil berulang kali dalam satu rentang singkat.
    _syncDebounce?.cancel();
    _syncDebounce = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      final activeFinance = _financeRef;
      if (activeFinance == null ||
          activeFinance.isLoading ||
          activeFinance.loadFailed)
        return;
      unawaited(
        HomeWidgetSyncService.instance.syncFromFinance(
          activeFinance,
          userName: _authRef?.displayName ?? 'Kamu',
        ),
      );
      final notifications = _notificationRef;
      if (notifications != null) {
        unawaited(
          notifications.syncWithFinance(
            activeFinance,
            allowanceCycleDay: _authRef?.profile?.allowanceCycleDay ?? 1,
          ),
        );
      }
    });
  }

  /// Widget dan notifikasi tidak boleh membuka apa pun di balik layar kunci,
  /// misalnya mikrofon untuk catat suara.
  void _runWhenUnlocked(VoidCallback action) {
    final lock = _lockRef;
    if (lock == null) return action();
    lock.runWhenUnlocked(action);
  }

  void _dispatchHomeWidgetAction(HomeWidgetAction action) =>
      _runWhenUnlocked(() => _openHomeWidgetAction(action));

  /// Menutup halaman yang masih terbuka supaya tab yang dituju kelihatan.
  void _showShell() => Navigator.of(context).popUntil((route) => route.isFirst);

  void _openHomeWidgetAction(HomeWidgetAction action) {
    if (!mounted) return;
    if (const {
      HomeWidgetAction.scan,
      HomeWidgetAction.tabungan,
      HomeWidgetAction.tagihan,
      HomeWidgetAction.budget,
      HomeWidgetAction.home,
    }.contains(action)) {
      _showShell();
    }
    switch (action) {
      case HomeWidgetAction.catat:
        TransactionCalculatorPage.open(
          context,
          initialType: TransactionType.expense,
        );
      case HomeWidgetAction.isiSaldo:
        TransactionCalculatorPage.open(
          context,
          initialType: TransactionType.income,
        );
      case HomeWidgetAction.scan:
        _setTab(2);
      case HomeWidgetAction.suara:
        VoiceExpensePage.open(context);
      case HomeWidgetAction.tabungan:
        _openPlanningTab(PlanningTab.savings);
      case HomeWidgetAction.tagihan:
        _openPlanningTab(PlanningTab.bills);
      case HomeWidgetAction.budget:
        _openPlanningTab(PlanningTab.budgets);
      case HomeWidgetAction.streak:
        final finance = _financeRef;
        if (finance != null) {
          StreakDetailPage.open(
            context,
            streak: finance.loggingStreak,
            onLogNow: () => TransactionCalculatorPage.open(
              context,
              initialType: TransactionType.expense,
            ),
          );
        }
      case HomeWidgetAction.home:
        _setTab(0);
    }
  }

  void _handleNotificationTap() {
    if (!mounted) return;
    final action = _notificationRef?.consumePendingTapAction();
    if (action == null || action == RupopiNotificationAction.none) return;
    _runWhenUnlocked(() => _openNotificationAction(action));
  }

  void _openNotificationAction(RupopiNotificationAction action) {
    if (!mounted) return;
    if (const {
      RupopiNotificationAction.openHome,
      RupopiNotificationAction.openBills,
      RupopiNotificationAction.openBudgets,
      RupopiNotificationAction.openSavings,
    }.contains(action)) {
      _showShell();
    }
    switch (action) {
      case RupopiNotificationAction.openHome:
        _setTab(0);
      case RupopiNotificationAction.openVoice:
        VoiceExpensePage.open(context);
      case RupopiNotificationAction.openQuickRecord:
        TransactionCalculatorPage.open(
          context,
          initialType: TransactionType.expense,
        );
      case RupopiNotificationAction.openBills:
        _openPlanningTab(PlanningTab.bills);
      case RupopiNotificationAction.openBudgets:
        _openPlanningTab(PlanningTab.budgets);
      case RupopiNotificationAction.openSavings:
        _openPlanningTab(PlanningTab.savings);
      case RupopiNotificationAction.openInsight:
        InsightPage.open(context, initialTab: InsightTab.statistics);
      case RupopiNotificationAction.none:
        break;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(
        _notificationRef?.refreshPermissions(rescheduleIfChanged: true),
      );
      _hasQuickLogsToCheck = true;
      unawaited(_takeQuickLogs());
      final finance = _financeRef;
      if (finance == null || !finance.isManualOfflineMode) {
        _sharedRef?.reconnectIfNeeded();
        final auth = _authRef;
        if (auth != null) {
          unawaited(
            _betaRef?.revalidateIfOfflineGrace(
              auth.user,
              isFirebaseReady: auth.isFirebaseReady,
            ),
          );
        }
      }
    }
  }

  @override
  void dispose() {
    _syncDebounce?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _widgetClickSub?.cancel();
    _authRef?.removeListener(_handleProfileChanged);
    _financeRef?.removeListener(_handleFinanceChanged);
    _notificationRef?.removeListener(_handleNotificationTap);
    super.dispose();
  }

  void _setTab(int index, {bool recordHistory = true}) {
    if (index == _tabIndex) return;
    setState(() {
      if (recordHistory) {
        if (_tabHistory.isEmpty || _tabHistory.last != _tabIndex) {
          _tabHistory.add(_tabIndex);
          if (_tabHistory.length > _maxHistoryLength) {
            _tabHistory.removeAt(0);
          }
        }
      }
      _tabIndex = index;
      if (index != 2) _visitedTabs.add(index);
      _lastExitAttempt = null;
    });
  }

  void _openPlanningTab(PlanningTab tab) {
    setState(() => _planningInitialTab = tab);
    _setTab(1);
  }

  void _handleSystemBack() {
    // 1. Give the active tab first chance to step back internally
    //    (e.g. Receipt Review -> Live Camera, Planning sub-tab, or Home search).
    if (_childBackController.handleBack()) {
      _lastExitAttempt = null;
      return;
    }

    // 2. Pop visited tab history so Back always returns to the previous page.
    if (_tabHistory.isNotEmpty) {
      final previousTab = _tabHistory.removeLast();
      setState(() {
        _tabIndex = previousTab;
        _lastExitAttempt = null;
      });
      return;
    }

    // 3. Safety net: if not on Beranda and history is empty, return to Beranda.
    if (_tabIndex != 0) {
      setState(() {
        _tabIndex = 0;
        _lastExitAttempt = null;
      });
      return;
    }

    // 4. Already at root Beranda: require double-back within 2 seconds to exit.
    final now = DateTime.now();
    if (_lastExitAttempt != null &&
        now.difference(_lastExitAttempt!) < const Duration(seconds: 2)) {
      SystemNavigator.pop();
      return;
    }

    _lastExitAttempt = now;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      const SnackBar(
        content: Text('Tekan kembali sekali lagi untuk keluar dari Rupopi'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = context.select<FinanceProvider, bool>((p) => p.isLoading);
    final loadProblem = context.select<FinanceProvider, String?>(
      (p) => p.loadFailed ? p.lastError : null,
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleSystemBack();
      },
      child: Scaffold(
        backgroundColor: SakuColors.canvas,
        extendBody: true,
        body: isLoading
            ? const RupiLoadingView(message: 'Memuat catatanmu...')
            : loadProblem != null
            ? RupiLoadingView(
                message: loadProblem,
                onRetry: () => context.read<FinanceProvider>().initialize(),
              )
            : Stack(
                fit: StackFit.expand,
                children: [
                  // Tab utama (Beranda, Rencana, Dompet, Profil) dibuat lazy
                  // lalu dipertahankan di memori agar perpindahan tab instan
                  // tanpa membongkar ulang state & posisi scroll.
                  // Tab 2 (Scan) tetap on-demand agar kamera selalu dilepas saat keluar.
                  IndexedStack(
                    index: _tabIndex,
                    children: [
                      HomePage(
                        onNavigateTab: _setTab,
                        onOpenPlanningTab: _openPlanningTab,
                        backController: _tabIndex == 0
                            ? _childBackController
                            : null,
                      ),
                      if (_visitedTabs.contains(1))
                        PlanningPage(
                          onNavigateToScanner: () => _setTab(2),
                          initialTab: _planningInitialTab,
                          backController: _tabIndex == 1
                              ? _childBackController
                              : null,
                        )
                      else
                        const SizedBox.shrink(),
                      if (_tabIndex == 2)
                        ScannerPage(
                          onReceiptSaved: () => _setTab(0),
                          onBack: _handleSystemBack,
                          backController: _childBackController,
                        )
                      else
                        const SizedBox.shrink(),
                      if (_visitedTabs.contains(3))
                        const WalletsPage()
                      else
                        const SizedBox.shrink(),
                      if (_visitedTabs.contains(4))
                        const AccountPage(embeddedInShell: true)
                      else
                        const SizedBox.shrink(),
                    ],
                  ),
                  if (_tabIndex != 2)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: FloatingNavDock(
                        currentIndex: _tabIndex,
                        onSelected: _setTab,
                        onCenterLongPress: () => VoiceExpensePage.open(context),
                        onVoiceTap: () => VoiceExpensePage.open(context),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
