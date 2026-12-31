import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../data/budget_model.dart';
import '../../data/category_catalog.dart';
import '../../data/notification_model.dart';
import '../../lib/formatters.dart';
import '../../lib/notification_planner.dart';
import '../../lib/notification_service.dart';
import 'finance_provider.dart';

/// App-wide notification manager that coordinates:
/// - OS-level scheduled local notifications (daily no-log reminders, bill due
///   dates, weekly check-ins, payday savings, and user custom reminders)
/// - Instant notifications when expenses cross budget thresholds (>=80% / >=100%)
/// - Persistent in-app Notification Center feed with read/dismiss state.
class NotificationProvider extends ChangeNotifier {
  NotificationProvider({
    LocalNotificationClient? client,
    DateTime Function()? clock,
  }) : _client = client ?? FlutterLocalNotificationService(),
       _clock = clock ?? DateTime.now;

  static const _prefsKeyPrefix = 'rupopi_notif_prefs_v1_';
  static const _customKeyPrefix = 'rupopi_notif_custom_v1_';
  static const _readKeyPrefix = 'rupopi_notif_read_v1_';
  static const _dismissedKeyPrefix = 'rupopi_notif_dismissed_v1_';
  static const _historyKeyPrefix = 'rupopi_notif_history_v1_';
  static const _budgetSentKeyPrefix = 'rupopi_notif_budget_sent_v1_';
  static const _uuid = Uuid();

  final LocalNotificationClient _client;
  final DateTime Function() _clock;

  String _scopeKey = 'guest_demo';
  bool _initialized = false;
  bool _permissionGranted = false;
  bool _exactAlarmsGranted = true;
  bool _hasLoggedToday = false;
  int _allowanceCycleDay = 1;
  String? _lastSyncFingerprint;

  NotificationPreferences _preferences = const NotificationPreferences();
  List<CustomReminderModel> _customReminders = const [];
  List<NotificationItemModel> _historyItems = const [];
  List<NotificationItemModel> _inboxItems = const [];
  List<ScheduledNotificationPlan> _scheduledPlans = const [];
  Set<String> _readIds = <String>{};
  Set<String> _dismissedIds = <String>{};
  Set<String> _sentBudgetAlertKeys = <String>{};
  RupopiNotificationAction? _pendingTapAction;

  FinanceProvider? _lastFinance;

  bool get isInitialized => _initialized;
  bool get permissionGranted => _permissionGranted;
  bool get exactAlarmsGranted => _exactAlarmsGranted;
  bool get needsSystemSetup =>
      _preferences.enabled && (!_permissionGranted || !_exactAlarmsGranted);
  bool get hasLoggedToday => _hasLoggedToday;
  NotificationPreferences get preferences => _preferences;
  List<CustomReminderModel> get customReminders =>
      List.unmodifiable(_customReminders);
  List<NotificationItemModel> get items => List.unmodifiable(_inboxItems);
  List<ScheduledNotificationPlan> get scheduledPlans =>
      List.unmodifiable(_scheduledPlans);
  int get unreadCount => _inboxItems.where((i) => !i.isRead).length;
  RupopiNotificationAction? get pendingTapAction => _pendingTapAction;

  /// Versi pendek untuk baris pengaturan di Profil.
  String get settingsValue {
    if (!_preferences.enabled) return 'Mati';
    final slots = _preferences.activeSlots;
    return switch (slots.length) {
      0 => 'Aktif',
      1 => 'Pukul ${_preferences.timeOf(slots.first).label}',
      final count => '$count kali sehari',
    };
  }

  /// Ajakan mencatat berikutnya, misalnya "besok pukul 07:00". Null kalau
  /// semuanya dimatikan.
  String? get nextLogReminder {
    final upcoming = [
      for (final plan in _scheduledPlans)
        if (plan.category.invitesLogging) plan.scheduledAt,
    ];
    if (upcoming.isEmpty) return null;
    final next = upcoming.reduce((a, b) => a.isBefore(b) ? a : b);
    final now = _clock();
    final days = DateTime(
      next.year,
      next.month,
      next.day,
    ).difference(DateTime(now.year, now.month, now.day)).inDays;
    final day = switch (days) {
      0 => 'hari ini',
      1 => 'besok',
      _ => '$days hari lagi',
    };
    return '$day pukul ${SakuFormatters.clock(next)}';
  }

  String get settingsSummary {
    if (!_preferences.enabled) return 'Notifikasi dimatikan';
    final customActive = _customReminders.where((r) => r.isEnabled).length;
    final parts = <String>[];
    final slots = _preferences.activeSlots;
    if (slots.length == 1) {
      parts.add('Harian ${_preferences.timeOf(slots.first).label}');
    } else if (slots.isNotEmpty) {
      parts.add('Paling banyak ${slots.length} ajakan sehari');
    }
    final otherCount = _preferences.otherFeatureCount + customActive;
    if (otherCount > 0) {
      parts.add('$otherCount pengingat lain');
    }
    return parts.isEmpty ? 'Aktif' : parts.join(', ');
  }

  RupopiNotificationAction? consumePendingTapAction() {
    final action = _pendingTapAction;
    _pendingTapAction = null;
    return action;
  }

  Future<void> initialize({
    String scopeKey = 'guest_demo',
    int allowanceCycleDay = 1,
    bool requestPermissionOnInit = false,
  }) async {
    final scopeChanged = scopeKey != _scopeKey;
    _scopeKey = scopeKey;
    _allowanceCycleDay = allowanceCycleDay.clamp(1, 31);

    if (!_initialized) {
      await _client.initialize(
        onSelectPayload: (payload) {
          final action = RupopiNotificationActionX.fromPayload(payload);
          if (action != RupopiNotificationAction.none) {
            _pendingTapAction = action;
            notifyListeners();
          }
        },
      );
      final launchPayload = await _client.getLaunchPayload();
      final launchAction = RupopiNotificationActionX.fromPayload(launchPayload);
      if (launchAction != RupopiNotificationAction.none) {
        _pendingTapAction = launchAction;
      }
      _initialized = true;
    }

    if (scopeChanged || _lastSyncFingerprint == null) {
      await _loadLocalState();
    }

    var status = await _client.checkPermissions();
    _permissionGranted = status.notificationsEnabled;
    _exactAlarmsGranted = status.exactAlarmsEnabled;

    if (requestPermissionOnInit && _preferences.enabled && !_permissionGranted) {
      await _client.requestPermission();
      status = await _client.checkPermissions();
      _permissionGranted = status.notificationsEnabled;
      _exactAlarmsGranted = status.exactAlarmsEnabled;
    }

    if (_lastFinance != null) {
      await syncWithFinance(
        _lastFinance!,
        allowanceCycleDay: _allowanceCycleDay,
        forceReschedule: true,
      );
    } else {
      notifyListeners();
    }
  }

  /// Re-queries OS notification & exact-alarm permissions (e.g. when returning
  /// from Android Settings) and upgrades scheduled alarms to exact mode once
  /// granted.
  Future<void> refreshPermissions({bool rescheduleIfChanged = true}) async {
    final prevPerm = _permissionGranted;
    final prevExact = _exactAlarmsGranted;
    final status = await _client.checkPermissions();
    _permissionGranted = status.notificationsEnabled;
    _exactAlarmsGranted = status.exactAlarmsEnabled;

    final changed =
        prevPerm != _permissionGranted || prevExact != _exactAlarmsGranted;
    final gainedCapability =
        (!prevPerm && _permissionGranted) ||
        (!prevExact && _exactAlarmsGranted);

    if (rescheduleIfChanged &&
        gainedCapability &&
        _preferences.enabled &&
        _lastFinance != null) {
      await syncWithFinance(
        _lastFinance!,
        allowanceCycleDay: _allowanceCycleDay,
        forceReschedule: true,
        emitInstantBudgetAlerts: false,
      );
      return;
    }
    if (changed) {
      notifyListeners();
    }
  }

  Future<bool> requestSystemPermission() async {
    await _client.requestPermission();
    final status = await _client.checkPermissions();
    _permissionGranted = status.notificationsEnabled;
    _exactAlarmsGranted = status.exactAlarmsEnabled;
    if (_permissionGranted && _lastFinance != null) {
      await syncWithFinance(
        _lastFinance!,
        allowanceCycleDay: _allowanceCycleDay,
        forceReschedule: true,
        emitInstantBudgetAlerts: false,
      );
    } else {
      notifyListeners();
    }
    return _permissionGranted;
  }

  Future<bool> requestExactAlarmPermission() async {
    await _client.requestExactAlarmPermission();
    final status = await _client.checkPermissions();
    _permissionGranted = status.notificationsEnabled;
    _exactAlarmsGranted = status.exactAlarmsEnabled;
    if (_exactAlarmsGranted && _preferences.enabled && _lastFinance != null) {
      await syncWithFinance(
        _lastFinance!,
        allowanceCycleDay: _allowanceCycleDay,
        forceReschedule: true,
        emitInstantBudgetAlerts: false,
      );
    } else {
      notifyListeners();
    }
    return _exactAlarmsGranted;
  }

  Future<bool> openSystemNotificationSettings() {
    return _client.openSystemNotificationSettings();
  }

  /// Synchronizes in-app Notification Center items, smart OS schedules, and
  /// real-time budget threshold alerts with the latest [FinanceProvider] state.
  Future<void> syncWithFinance(
    FinanceProvider finance, {
    int? allowanceCycleDay,
    bool forceReschedule = false,
    bool emitInstantBudgetAlerts = true,
  }) async {
    _lastFinance = finance;
    if (allowanceCycleDay != null) {
      _allowanceCycleDay = allowanceCycleDay.clamp(1, 31);
    }
    if (finance.isLoading) return;

    final now = _clock();
    _hasLoggedToday = RupopiNotificationPlanner.hasLoggedTransactionOnDay(
      finance.transactions,
      now,
    );

    final spendMap = finance.currentMonthSpendByCategory;
    final budgets = finance.currentMonthBudgets;

    // 1. Detect newly crossed budget thresholds (>=80% or >=100%) and emit instant alert
    if (emitInstantBudgetAlerts &&
        _preferences.enabled &&
        _preferences.budgetAlerts) {
      await _checkAndTriggerBudgetAlerts(
        budgets: budgets,
        spendByCategory: spendMap,
        now: now,
      );
    }

    // 2. Rebuild live + historical inbox feed
    _inboxItems = RupopiNotificationPlanner.buildInboxItems(
      preferences: _preferences,
      transactions: finance.transactions,
      currentMonthBudgets: budgets,
      spendByCategory: spendMap,
      billsDebts: finance.billsDebts,
      savingsGoals: finance.savingsGoals,
      streak: finance.loggingStreak,
      weeklyInsight: finance.weeklyCheckInInsight,
      customReminders: _customReminders,
      historyItems: _historyItems,
      readIds: _readIds,
      dismissedIds: _dismissedIds,
      now: now,
    );

    // 3. Recompute and sync OS-level scheduled notifications only when inputs change
    final nextPlans = RupopiNotificationPlanner.buildScheduledPlans(
      preferences: _preferences,
      transactions: finance.transactions,
      billsDebts: finance.billsDebts,
      streak: finance.loggingStreak,
      allowanceCycleDay: _allowanceCycleDay,
      customReminders: _customReminders,
      now: now,
    );

    final fingerprint = _computeScheduleFingerprint(nextPlans);
    if (forceReschedule || fingerprint != _lastSyncFingerprint) {
      _scheduledPlans = nextPlans;
      _lastSyncFingerprint = fingerprint;
      if (_preferences.enabled) {
        await _client.syncScheduled(nextPlans);
      } else {
        await _client.cancelAll();
      }
    }

    notifyListeners();
  }

  /// Membatalkan semua notifikasi dan riwayatnya setelah keluar akun, karena
  /// isinya memuat nama dan nominal tagihan. Pengaturan dan pengingat buatan
  /// sendiri tetap disimpan untuk saat pemiliknya masuk lagi.
  Future<void> clearForSignOut() async {
    _lastFinance = null;
    _lastSyncFingerprint = null;
    _scheduledPlans = const [];
    _inboxItems = const [];
    _historyItems = const [];
    _pendingTapAction = null;
    await _persistHistory();
    try {
      await _client.cancelAll();
    } catch (_) {
      // Keluar akun tetap jalan walau notifikasinya belum bisa dibatalkan.
    }
    notifyListeners();
  }

  Future<void> _checkAndTriggerBudgetAlerts({
    required List<BudgetModel> budgets,
    required Map<String, double> spendByCategory,
    required DateTime now,
  }) async {
    var addedAlert = false;
    for (final b in budgets) {
      final spent = spendByCategory[b.categoryId] ?? 0;
      if (spent <= 0 || b.limitAmount <= 0) continue;
      final health = b.evaluateHealth(spent);
      if (health != BudgetHealth.warning && health != BudgetHealth.exceeded) {
        continue;
      }

      final tier = health == BudgetHealth.exceeded ? 'exceeded' : 'warn';
      final key = '${b.id}_${b.monthKey}_$tier';
      if (_sentBudgetAlertKeys.contains(key)) continue;

      _sentBudgetAlertKeys.add(key);
      addedAlert = true;

      final cat = CategoryCatalog.byId(b.categoryId);
      final pct = ((spent / b.limitAmount) * 100).round();
      final title = health == BudgetHealth.exceeded
          ? 'Budget ${cat.label} terlampaui'
          : 'Budget ${cat.label} mencapai $pct%';
      final body = health == BudgetHealth.exceeded
          ? 'Pengeluaran ${SakuFormatters.rupiah(spent)} melewati limit ${SakuFormatters.rupiah(b.limitAmount)}.'
          : 'Sisa budget ${SakuFormatters.rupiah((b.limitAmount - spent).clamp(0, double.infinity))} bulan ini.';

      await _client.showInstant(
        id: 8000 + (key.hashCode.abs() % 900),
        title: title,
        body: body,
        category: RupopiNotificationCategory.budgetAlert,
        action: RupopiNotificationAction.openBudgets,
      );
    }

    if (addedAlert) {
      await _persistSentBudgetKeys();
    }
  }

  Future<void> updatePreferences(NotificationPreferences next) async {
    final enablingMaster = !_preferences.enabled && next.enabled;
    _preferences = next;
    await _persistPreferences();

    if (enablingMaster && !_permissionGranted) {
      _permissionGranted = await _client.requestPermission();
    }

    if (_lastFinance != null) {
      await syncWithFinance(
        _lastFinance!,
        allowanceCycleDay: _allowanceCycleDay,
        forceReschedule: true,
        emitInstantBudgetAlerts: false,
      );
    } else {
      if (!next.enabled) {
        await _client.cancelAll();
      }
      notifyListeners();
    }
  }

  Future<void> addCustomReminder({
    required String title,
    String note = '',
    required DateTime scheduledAt,
    bool repeatDaily = false,
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) return;

    final reminder = CustomReminderModel(
      id: _uuid.v4(),
      title: cleanTitle,
      note: note.trim(),
      scheduledAt: scheduledAt,
      repeatDaily: repeatDaily,
      isEnabled: true,
    );
    _customReminders = [reminder, ..._customReminders];
    await _persistCustomReminders();

    if (_preferences.enabled && !_permissionGranted) {
      _permissionGranted = await _client.requestPermission();
    }

    if (_lastFinance != null) {
      await syncWithFinance(
        _lastFinance!,
        allowanceCycleDay: _allowanceCycleDay,
        forceReschedule: true,
        emitInstantBudgetAlerts: false,
      );
    } else {
      notifyListeners();
    }
  }

  Future<void> toggleCustomReminder(String id, bool enabled) async {
    _customReminders = _customReminders
        .map((r) => r.id == id ? r.copyWith(isEnabled: enabled) : r)
        .toList();
    await _persistCustomReminders();

    if (_lastFinance != null) {
      await syncWithFinance(
        _lastFinance!,
        allowanceCycleDay: _allowanceCycleDay,
        forceReschedule: true,
        emitInstantBudgetAlerts: false,
      );
    } else {
      notifyListeners();
    }
  }

  Future<void> deleteCustomReminder(String id) async {
    _customReminders = _customReminders.where((r) => r.id != id).toList();
    await _persistCustomReminders();

    if (_lastFinance != null) {
      await syncWithFinance(
        _lastFinance!,
        allowanceCycleDay: _allowanceCycleDay,
        forceReschedule: true,
        emitInstantBudgetAlerts: false,
      );
    } else {
      notifyListeners();
    }
  }

  Future<bool> sendTestNotification() async {
    var status = await _client.checkPermissions();
    _permissionGranted = status.notificationsEnabled;
    _exactAlarmsGranted = status.exactAlarmsEnabled;
    if (!_permissionGranted) {
      await _client.requestPermission();
      status = await _client.checkPermissions();
      _permissionGranted = status.notificationsEnabled;
      _exactAlarmsGranted = status.exactAlarmsEnabled;
    }
    final now = _clock();
    final title = _hasLoggedToday
        ? 'Notifikasi Rupopi aktif'
        : 'Belum ada catatan hari ini';
    final body = _hasLoggedToday
        ? 'Begini tampilan pengingatmu nanti.'
        : 'Contoh pengingat harian Rupopi. Yuk catat transaksimu biar keuangan selalu terpantau.';

    final sent = await _client.showInstant(
      id: 9900 + (now.millisecondsSinceEpoch % 900),
      title: title,
      body: body,
      category: RupopiNotificationCategory.dailyReminder,
      action: RupopiNotificationAction.openQuickRecord,
    );

    final item = NotificationItemModel(
      id: 'test_${now.millisecondsSinceEpoch}',
      title: title,
      body: body,
      category: RupopiNotificationCategory.dailyReminder,
      createdAt: now,
      action: RupopiNotificationAction.openQuickRecord,
      actionLabel: 'Catat',
      isRead: false,
    );
    _historyItems = [item, ..._historyItems.take(24)];
    await _persistHistory();
    if (_lastFinance != null) {
      await syncWithFinance(
        _lastFinance!,
        allowanceCycleDay: _allowanceCycleDay,
        forceReschedule: false,
        emitInstantBudgetAlerts: false,
      );
    } else {
      _inboxItems = [item, ..._inboxItems];
      notifyListeners();
    }
    return sent;
  }

  Future<void> markAsRead(String id) async {
    if (_readIds.contains(id)) return;
    _readIds = {..._readIds, id};
    _inboxItems = _inboxItems
        .map((i) => i.id == id ? i.copyWith(isRead: true) : i)
        .toList();
    _historyItems = _historyItems
        .map((i) => i.id == id ? i.copyWith(isRead: true) : i)
        .toList();
    await _persistReadAndDismissed();
    notifyListeners();
  }

  Future<void> markAllAsRead() async {
    final allIds = _inboxItems.map((e) => e.id);
    _readIds = {..._readIds, ...allIds};
    _inboxItems = _inboxItems.map((i) => i.copyWith(isRead: true)).toList();
    _historyItems = _historyItems.map((i) => i.copyWith(isRead: true)).toList();
    await _persistReadAndDismissed();
    await _persistHistory();
    notifyListeners();
  }

  Future<void> dismissItem(String id) async {
    _dismissedIds = {..._dismissedIds, id};
    _inboxItems = _inboxItems.where((i) => i.id != id).toList();
    _historyItems = _historyItems.where((i) => i.id != id).toList();
    await _persistReadAndDismissed();
    await _persistHistory();
    notifyListeners();
  }

  String _computeScheduleFingerprint(List<ScheduledNotificationPlan> plans) {
    final buf = StringBuffer('${_preferences.enabled}|');
    for (final p in plans) {
      buf.write(
        '${p.id}:${p.title}:${p.scheduledAt.toIso8601String()}:${p.repeatDaily}:${p.repeatWeekly};',
      );
    }
    return buf.toString();
  }

  Future<void> _loadLocalState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawPrefs = prefs.getString('$_prefsKeyPrefix$_scopeKey');
      if (rawPrefs != null) {
        _preferences = NotificationPreferences.fromJson(
          jsonDecode(rawPrefs) as Map<String, dynamic>,
        );
      } else {
        _preferences = const NotificationPreferences();
      }

      final rawCustom = prefs.getString('$_customKeyPrefix$_scopeKey');
      if (rawCustom != null) {
        final decoded = jsonDecode(rawCustom) as List<dynamic>;
        _customReminders = decoded
            .map((e) => CustomReminderModel.fromJson(e as Map<String, dynamic>))
            .toList();
      } else {
        _customReminders = const [];
      }

      final rawHistory = prefs.getString('$_historyKeyPrefix$_scopeKey');
      if (rawHistory != null) {
        final decoded = jsonDecode(rawHistory) as List<dynamic>;
        _historyItems = decoded
            .map(
              (e) => NotificationItemModel.fromJson(e as Map<String, dynamic>),
            )
            .toList();
      } else {
        _historyItems = const [];
      }

      _readIds =
          (prefs.getStringList('$_readKeyPrefix$_scopeKey') ?? const []).toSet();
      _dismissedIds =
          (prefs.getStringList('$_dismissedKeyPrefix$_scopeKey') ?? const [])
              .toSet();
      _sentBudgetAlertKeys =
          (prefs.getStringList('$_budgetSentKeyPrefix$_scopeKey') ?? const [])
              .toSet();
    } catch (_) {
      // Keep safe defaults if storage is unavailable.
    }
  }

  Future<void> _persistPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        '$_prefsKeyPrefix$_scopeKey',
        jsonEncode(_preferences.toJson()),
      );
    } catch (_) {}
  }

  Future<void> _persistCustomReminders() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        '$_customKeyPrefix$_scopeKey',
        jsonEncode(_customReminders.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<void> _persistHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        '$_historyKeyPrefix$_scopeKey',
        jsonEncode(_historyItems.take(25).map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<void> _persistReadAndDismissed() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        '$_readKeyPrefix$_scopeKey',
        _readIds.take(120).toList(),
      );
      await prefs.setStringList(
        '$_dismissedKeyPrefix$_scopeKey',
        _dismissedIds.take(120).toList(),
      );
    } catch (_) {}
  }

  Future<void> _persistSentBudgetKeys() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        '$_budgetSentKeyPrefix$_scopeKey',
        _sentBudgetAlertKeys.take(80).toList(),
      );
    } catch (_) {}
  }
}
