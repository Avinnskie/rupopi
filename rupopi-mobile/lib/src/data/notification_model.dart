enum RupopiNotificationCategory {
  dailyReminder,
  billDue,
  budgetAlert,
  savingsPayday,
  weeklyCheckIn,
  customReminder,
}

extension RupopiNotificationCategoryX on RupopiNotificationCategory {
  String get label => switch (this) {
    RupopiNotificationCategory.dailyReminder => 'Catat Harian',
    RupopiNotificationCategory.billDue => 'Tagihan',
    RupopiNotificationCategory.budgetAlert => 'Budget',
    RupopiNotificationCategory.savingsPayday => 'Tabungan',
    RupopiNotificationCategory.weeklyCheckIn => 'Check-in',
    RupopiNotificationCategory.customReminder => 'Pengingat',
  };

  String get channelId => switch (this) {
    RupopiNotificationCategory.dailyReminder => 'rupopi_daily_reminder_v2',
    RupopiNotificationCategory.billDue => 'rupopi_bill_due_v2',
    RupopiNotificationCategory.budgetAlert => 'rupopi_budget_alert_v2',
    RupopiNotificationCategory.savingsPayday => 'rupopi_savings_payday_v2',
    RupopiNotificationCategory.weeklyCheckIn => 'rupopi_weekly_checkin_v2',
    RupopiNotificationCategory.customReminder => 'rupopi_custom_reminder_v2',
  };

  /// Legacy v1 channel IDs cleaned up on Android so Settings stays tidy.
  String get legacyChannelId => switch (this) {
    RupopiNotificationCategory.dailyReminder => 'rupopi_daily_reminder',
    RupopiNotificationCategory.billDue => 'rupopi_bill_due',
    RupopiNotificationCategory.budgetAlert => 'rupopi_budget_alert',
    RupopiNotificationCategory.savingsPayday => 'rupopi_savings_payday',
    RupopiNotificationCategory.weeklyCheckIn => 'rupopi_weekly_checkin',
    RupopiNotificationCategory.customReminder => 'rupopi_custom_reminder',
  };

  String get channelName => switch (this) {
    RupopiNotificationCategory.dailyReminder => 'Pengingat Catat Harian',
    RupopiNotificationCategory.billDue => 'Jatuh Tempo Tagihan',
    RupopiNotificationCategory.budgetAlert => 'Peringatan Budget',
    RupopiNotificationCategory.savingsPayday => 'Gajian & Tabungan',
    RupopiNotificationCategory.weeklyCheckIn => 'Check-in Mingguan',
    RupopiNotificationCategory.customReminder => 'Pengingat Kustom',
  };

  String get channelDescription => switch (this) {
    RupopiNotificationCategory.dailyReminder =>
      'Mengingatkan saat hari ini belum ada transaksi tercatat',
    RupopiNotificationCategory.billDue =>
      'Pengingat tagihan rutin dan hutang mendekati jatuh tempo',
    RupopiNotificationCategory.budgetAlert =>
      'Peringatan saat pengeluaran mendekati atau melewati limit budget',
    RupopiNotificationCategory.savingsPayday =>
      'Pengingat menyisihkan tabungan saat tanggal gajian atau mendekati tenggat',
    RupopiNotificationCategory.weeklyCheckIn =>
      'Ringkasan dan evaluasi pengeluaran mingguan Rupopi',
    RupopiNotificationCategory.customReminder =>
      'Pengingat keuangan kustom yang kamu buat sendiri',
  };
}

enum RupopiNotificationAction {
  openQuickRecord,
  openBills,
  openBudgets,
  openSavings,
  openInsight,
  none,
}

extension RupopiNotificationActionX on RupopiNotificationAction {
  String get payload => name;

  static RupopiNotificationAction fromPayload(String? raw) {
    if (raw == null || raw.isEmpty) return RupopiNotificationAction.none;
    return RupopiNotificationAction.values.firstWhere(
      (a) => a.name == raw,
      orElse: () => RupopiNotificationAction.none,
    );
  }
}

class NotificationItemModel {
  const NotificationItemModel({
    required this.id,
    required this.title,
    required this.body,
    required this.category,
    required this.createdAt,
    this.action = RupopiNotificationAction.none,
    this.actionLabel,
    this.isRead = false,
    this.isUrgent = false,
    this.isLiveComputed = false,
  });

  final String id;
  final String title;
  final String body;
  final RupopiNotificationCategory category;
  final DateTime createdAt;
  final RupopiNotificationAction action;
  final String? actionLabel;
  final bool isRead;
  final bool isUrgent;
  final bool isLiveComputed;

  NotificationItemModel copyWith({
    String? title,
    String? body,
    bool? isRead,
    bool? isUrgent,
  }) {
    return NotificationItemModel(
      id: id,
      title: title ?? this.title,
      body: body ?? this.body,
      category: category,
      createdAt: createdAt,
      action: action,
      actionLabel: actionLabel,
      isRead: isRead ?? this.isRead,
      isUrgent: isUrgent ?? this.isUrgent,
      isLiveComputed: isLiveComputed,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'category': category.name,
    'createdAt': createdAt.toIso8601String(),
    'action': action.name,
    'actionLabel': actionLabel,
    'isRead': isRead,
    'isUrgent': isUrgent,
  };

  factory NotificationItemModel.fromJson(Map<String, dynamic> json) {
    return NotificationItemModel(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      body: (json['body'] as String?) ?? '',
      category: RupopiNotificationCategory.values.firstWhere(
        (c) => c.name == json['category'],
        orElse: () => RupopiNotificationCategory.customReminder,
      ),
      createdAt:
          DateTime.tryParse((json['createdAt'] as String?) ?? '') ??
          DateTime.now(),
      action: RupopiNotificationActionX.fromPayload(json['action'] as String?),
      actionLabel: json['actionLabel'] as String?,
      isRead: (json['isRead'] as bool?) ?? false,
      isUrgent: (json['isUrgent'] as bool?) ?? false,
    );
  }
}

class NotificationPreferences {
  const NotificationPreferences({
    this.enabled = true,
    this.dailyNoLogReminder = true,
    this.dailyReminderHour = 20,
    this.dailyReminderMinute = 0,
    this.billReminders = true,
    this.budgetAlerts = true,
    this.weeklyCheckIn = true,
    this.paydaySavingsReminder = true,
  });

  final bool enabled;
  final bool dailyNoLogReminder;
  final int dailyReminderHour;
  final int dailyReminderMinute;
  final bool billReminders;
  final bool budgetAlerts;
  final bool weeklyCheckIn;
  final bool paydaySavingsReminder;

  String get formattedDailyTime {
    final hh = dailyReminderHour.clamp(0, 23).toString().padLeft(2, '0');
    final mm = dailyReminderMinute.clamp(0, 59).toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  int get activeFeatureCount {
    if (!enabled) return 0;
    var count = 0;
    if (dailyNoLogReminder) count++;
    if (billReminders) count++;
    if (budgetAlerts) count++;
    if (weeklyCheckIn) count++;
    if (paydaySavingsReminder) count++;
    return count;
  }

  NotificationPreferences copyWith({
    bool? enabled,
    bool? dailyNoLogReminder,
    int? dailyReminderHour,
    int? dailyReminderMinute,
    bool? billReminders,
    bool? budgetAlerts,
    bool? weeklyCheckIn,
    bool? paydaySavingsReminder,
  }) {
    return NotificationPreferences(
      enabled: enabled ?? this.enabled,
      dailyNoLogReminder: dailyNoLogReminder ?? this.dailyNoLogReminder,
      dailyReminderHour: dailyReminderHour ?? this.dailyReminderHour,
      dailyReminderMinute: dailyReminderMinute ?? this.dailyReminderMinute,
      billReminders: billReminders ?? this.billReminders,
      budgetAlerts: budgetAlerts ?? this.budgetAlerts,
      weeklyCheckIn: weeklyCheckIn ?? this.weeklyCheckIn,
      paydaySavingsReminder:
          paydaySavingsReminder ?? this.paydaySavingsReminder,
    );
  }

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'dailyNoLogReminder': dailyNoLogReminder,
    'dailyReminderHour': dailyReminderHour,
    'dailyReminderMinute': dailyReminderMinute,
    'billReminders': billReminders,
    'budgetAlerts': budgetAlerts,
    'weeklyCheckIn': weeklyCheckIn,
    'paydaySavingsReminder': paydaySavingsReminder,
  };

  factory NotificationPreferences.fromJson(Map<String, dynamic> json) {
    return NotificationPreferences(
      enabled: (json['enabled'] as bool?) ?? true,
      dailyNoLogReminder: (json['dailyNoLogReminder'] as bool?) ?? true,
      dailyReminderHour:
          ((json['dailyReminderHour'] as num?)?.toInt() ?? 20).clamp(0, 23),
      dailyReminderMinute:
          ((json['dailyReminderMinute'] as num?)?.toInt() ?? 0).clamp(0, 59),
      billReminders: (json['billReminders'] as bool?) ?? true,
      budgetAlerts: (json['budgetAlerts'] as bool?) ?? true,
      weeklyCheckIn: (json['weeklyCheckIn'] as bool?) ?? true,
      paydaySavingsReminder: (json['paydaySavingsReminder'] as bool?) ?? true,
    );
  }
}

class CustomReminderModel {
  const CustomReminderModel({
    required this.id,
    required this.title,
    this.note = '',
    required this.scheduledAt,
    this.repeatDaily = false,
    this.isEnabled = true,
  });

  final String id;
  final String title;
  final String note;
  final DateTime scheduledAt;
  final bool repeatDaily;
  final bool isEnabled;

  CustomReminderModel copyWith({
    String? title,
    String? note,
    DateTime? scheduledAt,
    bool? repeatDaily,
    bool? isEnabled,
  }) {
    return CustomReminderModel(
      id: id,
      title: title ?? this.title,
      note: note ?? this.note,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      repeatDaily: repeatDaily ?? this.repeatDaily,
      isEnabled: isEnabled ?? this.isEnabled,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'note': note,
    'scheduledAt': scheduledAt.toIso8601String(),
    'repeatDaily': repeatDaily,
    'isEnabled': isEnabled,
  };

  factory CustomReminderModel.fromJson(Map<String, dynamic> json) {
    return CustomReminderModel(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      note: (json['note'] as String?) ?? '',
      scheduledAt:
          DateTime.tryParse((json['scheduledAt'] as String?) ?? '') ??
          DateTime.now().add(const Duration(hours: 1)),
      repeatDaily: (json['repeatDaily'] as bool?) ?? false,
      isEnabled: (json['isEnabled'] as bool?) ?? true,
    );
  }
}

class NotificationPermissionStatus {
  const NotificationPermissionStatus({
    this.notificationsEnabled = true,
    this.exactAlarmsEnabled = true,
  });

  final bool notificationsEnabled;
  final bool exactAlarmsEnabled;

  bool get isFullyReady => notificationsEnabled && exactAlarmsEnabled;
}

class ScheduledNotificationPlan {
  const ScheduledNotificationPlan({
    required this.id,
    required this.title,
    required this.body,
    required this.scheduledAt,
    required this.category,
    this.action = RupopiNotificationAction.none,
    this.repeatDaily = false,
    this.repeatWeekly = false,
  });

  final int id;
  final String title;
  final String body;
  final DateTime scheduledAt;
  final RupopiNotificationCategory category;
  final RupopiNotificationAction action;
  final bool repeatDaily;
  final bool repeatWeekly;
}
