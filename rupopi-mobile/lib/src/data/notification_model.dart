enum RupopiNotificationCategory {
  dailyReminder,
  routineReminder,
  billDue,
  budgetAlert,
  savingsPayday,
  weeklyCheckIn,
  customReminder,
}

extension RupopiNotificationCategoryX on RupopiNotificationCategory {
  String get label => switch (this) {
    RupopiNotificationCategory.dailyReminder => 'Catat Harian',
    RupopiNotificationCategory.routineReminder => 'Catat Rutin',
    RupopiNotificationCategory.billDue => 'Tagihan',
    RupopiNotificationCategory.budgetAlert => 'Budget',
    RupopiNotificationCategory.savingsPayday => 'Tabungan',
    RupopiNotificationCategory.weeklyCheckIn => 'Check-in',
    RupopiNotificationCategory.customReminder => 'Pengingat',
  };

  String get channelId => switch (this) {
    RupopiNotificationCategory.dailyReminder => 'rupopi_daily_reminder_v2',
    RupopiNotificationCategory.routineReminder => 'rupopi_routine_reminder_v2',
    RupopiNotificationCategory.billDue => 'rupopi_bill_due_v2',
    RupopiNotificationCategory.budgetAlert => 'rupopi_budget_alert_v2',
    RupopiNotificationCategory.savingsPayday => 'rupopi_savings_payday_v2',
    RupopiNotificationCategory.weeklyCheckIn => 'rupopi_weekly_checkin_v2',
    RupopiNotificationCategory.customReminder => 'rupopi_custom_reminder_v2',
  };

  /// Legacy v1 channel IDs cleaned up on Android so Settings stays tidy.
  String get legacyChannelId => switch (this) {
    RupopiNotificationCategory.dailyReminder => 'rupopi_daily_reminder',
    RupopiNotificationCategory.routineReminder => 'rupopi_routine_reminder',
    RupopiNotificationCategory.billDue => 'rupopi_bill_due',
    RupopiNotificationCategory.budgetAlert => 'rupopi_budget_alert',
    RupopiNotificationCategory.savingsPayday => 'rupopi_savings_payday',
    RupopiNotificationCategory.weeklyCheckIn => 'rupopi_weekly_checkin',
    RupopiNotificationCategory.customReminder => 'rupopi_custom_reminder',
  };

  String get channelName => switch (this) {
    RupopiNotificationCategory.dailyReminder => 'Pengingat Catat Harian',
    RupopiNotificationCategory.routineReminder => 'Sarapan, Siang & Pulang Kerja',
    RupopiNotificationCategory.billDue => 'Jatuh Tempo Tagihan',
    RupopiNotificationCategory.budgetAlert => 'Peringatan Budget',
    RupopiNotificationCategory.savingsPayday => 'Gajian & Tabungan',
    RupopiNotificationCategory.weeklyCheckIn => 'Check-in Mingguan',
    RupopiNotificationCategory.customReminder => 'Pengingat Kustom',
  };

  String get channelDescription => switch (this) {
    RupopiNotificationCategory.dailyReminder =>
      'Mengingatkan saat hari ini belum ada transaksi tercatat',
    RupopiNotificationCategory.routineReminder =>
      'Pengingat ringan saat sarapan, makan siang, dan pulang kerja',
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

  /// Muncul di panel notifikasi tanpa menutupi layar, karena bisa datang
  /// beberapa kali sehari.
  bool get isQuiet => this == RupopiNotificationCategory.routineReminder;

  /// Mengajak mencatat, jadi notifikasinya punya tombol "Catat suara".
  bool get invitesLogging =>
      this == RupopiNotificationCategory.dailyReminder ||
      this == RupopiNotificationCategory.routineReminder;
}

enum RupopiNotificationAction {
  openHome,
  openQuickRecord,
  openVoice,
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

/// Waktu dalam sehari saat Rupopi mengajak mencatat.
enum ReminderSlot {
  morning('Sarapan', 'Mengawali hari dengan melihat uang yang aman dipakai'),
  lunch('Makan Siang', 'Dilewati kalau kamu baru saja mencatat'),
  afterWork('Pulang Kerja', 'Dilewati kalau kamu baru saja mencatat'),
  night('Pengingat Catat Harian', 'Ingatkan bila hari ini belum ada catatan');

  const ReminderSlot(this.label, this.hint);

  final String label;
  final String hint;
}

/// Jam satu pengingat, dan apakah pengingatnya menyala.
class ReminderTime {
  const ReminderTime(this.hour, this.minute, {this.isOn = true});

  final int hour;
  final int minute;
  final bool isOn;

  String get label =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  DateTime on(DateTime day) =>
      DateTime(day.year, day.month, day.day, hour, minute);

  ReminderTime switched(bool isOn) => ReminderTime(hour, minute, isOn: isOn);

  Map<String, Object> toJson() => {'h': hour, 'm': minute, 'on': isOn};

  /// [fallback] dipakai untuk pengaturan yang disimpan sebelum pengingat ini
  /// ada.
  static ReminderTime fromJson(Object? json, ReminderTime fallback) =>
      switch (json) {
        {'h': final num h, 'm': final num m, 'on': final bool isOn} =>
          ReminderTime(
            h.toInt().clamp(0, 23),
            m.toInt().clamp(0, 59),
            isOn: isOn,
          ),
        _ => fallback,
      };

  @override
  bool operator ==(Object other) =>
      other is ReminderTime &&
      other.hour == hour &&
      other.minute == minute &&
      other.isOn == isOn;

  @override
  int get hashCode => Object.hash(hour, minute, isOn);
}

class NotificationPreferences {
  const NotificationPreferences({
    this.enabled = true,
    this.morning = defaultMorning,
    this.lunch = defaultLunch,
    this.afterWork = defaultAfterWork,
    this.dailyNoLogReminder = true,
    this.dailyReminderHour = 20,
    this.dailyReminderMinute = 0,
    this.billReminders = true,
    this.budgetAlerts = true,
    this.weeklyCheckIn = true,
    this.paydaySavingsReminder = true,
  });

  static const defaultMorning = ReminderTime(7, 0);
  static const defaultLunch = ReminderTime(12, 30);
  static const defaultAfterWork = ReminderTime(17, 30);

  final bool enabled;
  final ReminderTime morning;
  final ReminderTime lunch;
  final ReminderTime afterWork;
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

  ReminderTime timeOf(ReminderSlot slot) => switch (slot) {
    ReminderSlot.morning => morning,
    ReminderSlot.lunch => lunch,
    ReminderSlot.afterWork => afterWork,
    ReminderSlot.night => ReminderTime(
      dailyReminderHour,
      dailyReminderMinute,
      isOn: dailyNoLogReminder,
    ),
  };

  NotificationPreferences withTime(ReminderSlot slot, ReminderTime time) =>
      switch (slot) {
        ReminderSlot.morning => copyWith(morning: time),
        ReminderSlot.lunch => copyWith(lunch: time),
        ReminderSlot.afterWork => copyWith(afterWork: time),
        ReminderSlot.night => copyWith(
          dailyNoLogReminder: time.isOn,
          dailyReminderHour: time.hour,
          dailyReminderMinute: time.minute,
        ),
      };

  /// Pengingat mencatat yang menyala, dari pagi ke malam.
  List<ReminderSlot> get activeSlots => [
    if (enabled)
      for (final slot in ReminderSlot.values)
        if (timeOf(slot).isOn) slot,
  ];

  /// Pengingat selain ajakan mencatat.
  int get otherFeatureCount {
    if (!enabled) return 0;
    var count = 0;
    if (billReminders) count++;
    if (budgetAlerts) count++;
    if (weeklyCheckIn) count++;
    if (paydaySavingsReminder) count++;
    return count;
  }

  NotificationPreferences copyWith({
    bool? enabled,
    ReminderTime? morning,
    ReminderTime? lunch,
    ReminderTime? afterWork,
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
      morning: morning ?? this.morning,
      lunch: lunch ?? this.lunch,
      afterWork: afterWork ?? this.afterWork,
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
    'morning': morning.toJson(),
    'lunch': lunch.toJson(),
    'afterWork': afterWork.toJson(),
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
      morning: ReminderTime.fromJson(json['morning'], defaultMorning),
      lunch: ReminderTime.fromJson(json['lunch'], defaultLunch),
      afterWork: ReminderTime.fromJson(json['afterWork'], defaultAfterWork),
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
    this.unneededSince,
  });

  final int id;
  final String title;
  final String body;
  final DateTime scheduledAt;
  final RupopiNotificationCategory category;
  final RupopiNotificationAction action;
  final bool repeatDaily;
  final bool repeatWeekly;

  /// Tidak perlu dikirim lagi kalau ada yang dicatat sejak waktu ini. Dipakai
  /// widget, yang bisa mencatat tanpa membuka aplikasi.
  final DateTime? unneededSince;
}
