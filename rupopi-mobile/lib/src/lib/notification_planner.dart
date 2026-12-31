import '../data/bill_debt_model.dart';
import '../data/budget_model.dart';
import '../data/category_catalog.dart';
import '../data/notification_model.dart';
import '../data/savings_goal_model.dart';
import '../data/transaction_model.dart';
import 'finance_planner_engine.dart';
import 'formatters.dart';
import 'payday.dart';
import 'reminder_copy.dart';

/// Pure deterministic planner that computes:
/// 1. OS-level scheduled local notifications (smart no-log daily reminders,
///    bill due dates, weekly check-in, payday savings, and custom reminders)
/// 2. Live in-app notification center feed merged with alert history.
class RupopiNotificationPlanner {
  const RupopiNotificationPlanner._();

  /// Nomor pengingat mencatat: seribu, hari ke berapa, lalu waktunya.
  static const int logReminderBaseId = 1000;
  static const int billReminderBaseId = 2000;
  static const int weeklyCheckInId = 3001;
  static const int paydayReminderId = 4001;
  static const int customReminderBaseId = 5000;

  /// Dihitung dari hari Rupopi terakhir dibuka: semua waktu pengingat dipakai
  /// di hari-hari pertama, lalu sekali sehari sampai [_dailyDays].
  static const _everySlotDays = 3;
  static const _dailyDays = 7;

  /// Sesudah itu hanya dua ajakan kembali. Yang mengabaikan pengingat selama
  /// seminggu lebih mungkin menghapus aplikasinya kalau terus diingatkan.
  static const _comebackDays = [9, 13];

  /// Returns true when the user has logged at least one regular transaction
  /// (expense, income, transfer, or savings) on [day].
  static bool hasLoggedTransactionOnDay(
    List<TransactionModel> transactions,
    DateTime day,
  ) => _hasLoggedBetween(
    transactions,
    DateTime(day.year, day.month, day.day),
    DateTime(day.year, day.month, day.day + 1),
  );

  static bool _hasLoggedBetween(
    List<TransactionModel> transactions,
    DateTime from,
    DateTime until,
  ) => transactions.any(
    (tx) =>
        !tx.isEntrusted &&
        !tx.occurredAt.isBefore(from) &&
        tx.occurredAt.isBefore(until),
  );

  /// Ajakan mencatat saat sarapan, makan siang, pulang kerja, dan malam.
  ///
  /// Makin lama Rupopi tidak dibuka, makin jarang. Yang baru saja mencatat
  /// tidak diingatkan lagi untuk waktu itu.
  static List<ScheduledNotificationPlan> _logReminders({
    required NotificationPreferences preferences,
    required List<TransactionModel> transactions,
    required LoggingStreakSummary streak,
    required DateTime now,
  }) {
    final slots = preferences.activeSlots;
    if (slots.isEmpty) return const [];
    final plans = <ScheduledNotificationPlan>[];
    final tomorrow = DateTime(now.year, now.month, now.day + 1);

    void add(
      int offset,
      ReminderSlot slot,
      (String, String) Function(DateTime day) copy, {
      Duration? quietFor,
    }) {
      final day = DateTime(now.year, now.month, now.day + offset);
      final at = preferences.timeOf(slot).on(day);
      if (!at.isAfter(now)) return;
      final since = quietFor == null ? day : at.subtract(quietFor);
      if (_hasLoggedBetween(transactions, since, tomorrow)) return;
      final (title, body) = copy(day);
      plans.add(
        ScheduledNotificationPlan(
          id: logReminderBaseId + offset * 10 + slot.index,
          title: title,
          body: body,
          scheduledAt: at,
          category: slot == ReminderSlot.night
              ? RupopiNotificationCategory.dailyReminder
              : RupopiNotificationCategory.routineReminder,
          action: slot == ReminderSlot.morning
              ? RupopiNotificationAction.openHome
              : RupopiNotificationAction.openQuickRecord,
          unneededSince: since,
        ),
      );
    }

    for (var offset = 0; offset < _everySlotDays; offset++) {
      for (final slot in slots) {
        final protectsStreak =
            slot == ReminderSlot.night &&
            offset == 0 &&
            streak.currentStreakDays > 0;
        add(
          offset,
          slot,
          (day) => protectsStreak
              ? (
                  'Jaga streak ${streak.currentStreakDays} harimu',
                  'Kamu belum mencatat transaksi hari ini. Catat 1 transaksi '
                      'singkat biar streakmu tetap aman.',
                )
              : ReminderCopy.of(slot, day),
          quietFor: switch (slot) {
            ReminderSlot.lunch ||
            ReminderSlot.afterWork => const Duration(hours: 2),
            _ => null,
          },
        );
      }
    }

    // Waktu paling akhir dalam sehari, saat pengeluarannya sudah lengkap.
    final last = slots.last;
    for (var offset = _everySlotDays; offset < _dailyDays; offset++) {
      add(offset, last, ReminderCopy.quieter);
    }
    for (final (index, offset) in _comebackDays.indexed) {
      add(
        offset,
        last,
        (_) => ReminderCopy.comeback(index),
        quietFor: const Duration(days: 3),
      );
    }
    return plans;
  }

  /// Semua notifikasi HP yang perlu dijadwalkan sekarang.
  ///
  /// Dijadwalkan satu per satu, bukan berulang, supaya pengingat hari ini bisa
  /// dilewati begitu ada yang dicatat. Dihitung ulang setiap catatannya
  /// berubah.
  static List<ScheduledNotificationPlan> buildScheduledPlans({
    required NotificationPreferences preferences,
    required List<TransactionModel> transactions,
    required List<BillDebtModel> billsDebts,
    required LoggingStreakSummary streak,
    required int allowanceCycleDay,
    required List<CustomReminderModel> customReminders,
    required DateTime now,
  }) {
    if (!preferences.enabled) return const [];

    final plans = <ScheduledNotificationPlan>[];

    // 1. Ajakan mencatat
    plans.addAll(
      _logReminders(
        preferences: preferences,
        transactions: transactions,
        streak: streak,
        now: now,
      ),
    );

    // 2. Upcoming Bill & Debt Due Reminders (H-1 at 09:00 and Due Day at 08:30)
    if (preferences.billReminders) {
      final unpaid = billsDebts
          .where((b) => b.status != SettlementStatus.paid)
          .toList()
        ..sort((a, b) => a.dueDate.compareTo(b.dueDate));

      var slot = 0;
      for (final bill in unpaid.take(10)) {
        final dayBefore = DateTime(
          bill.dueDate.year,
          bill.dueDate.month,
          bill.dueDate.day,
          9,
          0,
        ).subtract(const Duration(days: 1));
        if (dayBefore.isAfter(now)) {
          plans.add(
            ScheduledNotificationPlan(
              id: billReminderBaseId + (slot * 2),
              title: 'Besok jatuh tempo: ${bill.title}',
              body:
                  '${bill.counterparty} - ${SakuFormatters.rupiah(bill.remainingAmount)}',
              scheduledAt: dayBefore,
              category: RupopiNotificationCategory.billDue,
              action: RupopiNotificationAction.openBills,
            ),
          );
        }

        final onDueDay = DateTime(
          bill.dueDate.year,
          bill.dueDate.month,
          bill.dueDate.day,
          8,
          30,
        );
        if (onDueDay.isAfter(now)) {
          plans.add(
            ScheduledNotificationPlan(
              id: billReminderBaseId + (slot * 2) + 1,
              title: 'Jatuh tempo hari ini: ${bill.title}',
              body:
                  'Segera selesaikan ${SakuFormatters.rupiah(bill.remainingAmount)} untuk ${bill.counterparty}.',
              scheduledAt: onDueDay,
              category: RupopiNotificationCategory.billDue,
              action: RupopiNotificationAction.openBills,
            ),
          );
        }
        slot++;
      }
    }

    // 3. Weekly Check-in Reminder (every Sunday at 19:00)
    if (preferences.weeklyCheckIn) {
      var daysToSunday = (DateTime.sunday - now.weekday) % 7;
      var nextSunday = DateTime(
        now.year,
        now.month,
        now.day + daysToSunday,
        19,
        0,
      );
      if (!nextSunday.isAfter(now)) {
        nextSunday = nextSunday.add(const Duration(days: 7));
      }
      plans.add(
        ScheduledNotificationPlan(
          id: weeklyCheckInId,
          title: 'Waktunya Check-in Mingguan',
          body:
              'Tinjau pengeluaran minggu ini dan sesuaikan rencanamu untuk minggu depan.',
          scheduledAt: nextSunday,
          category: RupopiNotificationCategory.weeklyCheckIn,
          action: RupopiNotificationAction.openInsight,
          repeatWeekly: true,
        ),
      );
    }

    // 4. Payday & Savings Allocation Reminder (monthly cycle day at 09:00)
    if (preferences.paydaySavingsReminder) {
      var nextPayday = Payday.inMonth(
        now.year,
        now.month,
        allowanceCycleDay,
      ).add(const Duration(hours: 9));
      if (!nextPayday.isAfter(now)) {
        nextPayday = Payday.inMonth(
          now.year,
          now.month + 1,
          allowanceCycleDay,
        ).add(const Duration(hours: 9));
      }
      plans.add(
        ScheduledNotificationPlan(
          id: paydayReminderId,
          title: 'Hari gajian / kiriman tiba',
          body:
              'Sisihkan dana ke target tabunganmu lebih awal supaya rencana bulan ini tetap tenang.',
          scheduledAt: nextPayday,
          category: RupopiNotificationCategory.savingsPayday,
          action: RupopiNotificationAction.openSavings,
        ),
      );
    }

    // 5. Custom User Reminders (for anything else the user wants Rupopi to remind them about)
    var customIdx = 0;
    for (final reminder in customReminders) {
      if (!reminder.isEnabled || customIdx >= 40) continue;
      DateTime scheduled = reminder.scheduledAt;
      if (reminder.repeatDaily) {
        scheduled = DateTime(
          now.year,
          now.month,
          now.day,
          reminder.scheduledAt.hour,
          reminder.scheduledAt.minute,
        );
        if (!scheduled.isAfter(now)) {
          scheduled = scheduled.add(const Duration(days: 1));
        }
      } else if (!scheduled.isAfter(now)) {
        continue;
      }

      plans.add(
        ScheduledNotificationPlan(
          id: customReminderBaseId + customIdx,
          title: reminder.title,
          body: reminder.note.trim().isNotEmpty
              ? reminder.note.trim()
              : 'Pengingat yang kamu jadwalkan di Rupopi.',
          scheduledAt: scheduled,
          category: RupopiNotificationCategory.customReminder,
          action: RupopiNotificationAction.openQuickRecord,
          repeatDaily: reminder.repeatDaily,
        ),
      );
      customIdx++;
    }

    return plans;
  }

  /// Builds the live in-app Notification Center feed merged with persisted
  /// real-time notifications, applying read and dismissed state.
  static List<NotificationItemModel> buildInboxItems({
    required NotificationPreferences preferences,
    required List<TransactionModel> transactions,
    required List<BudgetModel> currentMonthBudgets,
    required Map<String, double> spendByCategory,
    required List<BillDebtModel> billsDebts,
    required List<SavingsGoalModel> savingsGoals,
    required LoggingStreakSummary streak,
    required WeeklyCheckInInsight? weeklyInsight,
    required List<CustomReminderModel> customReminders,
    required List<NotificationItemModel> historyItems,
    required Set<String> readIds,
    required Set<String> dismissedIds,
    required DateTime now,
  }) {
    final items = <NotificationItemModel>[];
    final seenIds = <String>{};

    void addItem(NotificationItemModel item) {
      if (dismissedIds.contains(item.id) || seenIds.contains(item.id)) return;
      seenIds.add(item.id);
      items.add(
        item.copyWith(isRead: item.isRead || readIds.contains(item.id)),
      );
    }

    final todayKey =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';

    // 1. Live Daily No-Log Reminder card
    if (preferences.enabled &&
        preferences.dailyNoLogReminder &&
        !hasLoggedTransactionOnDay(transactions, now)) {
      final hasStreak = streak.currentStreakDays > 0;
      addItem(
        NotificationItemModel(
          id: 'daily_nolog_$todayKey',
          title: hasStreak
              ? 'Belum ada catatan hari ini'
              : 'Yuk catat transaksimu hari ini',
          body: hasStreak
              ? 'Catat 1 transaksi singkat biar streak ${streak.currentStreakDays} harimu tetap aman. Pengingat aktif pukul ${preferences.formattedDailyTime}.'
              : 'Belum ada transaksi tercatat hari ini. Pengingat otomatis aktif pukul ${preferences.formattedDailyTime}.',
          category: RupopiNotificationCategory.dailyReminder,
          createdAt: now,
          action: RupopiNotificationAction.openQuickRecord,
          actionLabel: 'Catat',
          isUrgent: hasStreak || now.hour >= preferences.dailyReminderHour,
          isLiveComputed: true,
        ),
      );
    }

    // 2. Budget warnings & overspend
    if (preferences.enabled && preferences.budgetAlerts) {
      for (final b in currentMonthBudgets) {
        final spent = spendByCategory[b.categoryId] ?? 0;
        final health = b.evaluateHealth(spent);
        final cat = CategoryCatalog.byId(b.categoryId);
        if (health == BudgetHealth.exceeded) {
          addItem(
            NotificationItemModel(
              id: 'budget_exceeded_${b.id}_${b.monthKey}',
              title: 'Budget ${cat.label} terlampaui',
              body:
                  'Terpakai ${SakuFormatters.rupiah(spent)} dari limit ${SakuFormatters.rupiah(b.limitAmount)}.',
              category: RupopiNotificationCategory.budgetAlert,
              createdAt: now,
              action: RupopiNotificationAction.openBudgets,
              actionLabel: 'Cek Budget',
              isUrgent: true,
              isLiveComputed: true,
            ),
          );
        } else if (health == BudgetHealth.warning) {
          final pct = b.limitAmount > 0
              ? ((spent / b.limitAmount) * 100).round()
              : 0;
          addItem(
            NotificationItemModel(
              id: 'budget_warn_${b.id}_${b.monthKey}',
              title: 'Budget ${cat.label} sudah $pct%',
              body:
                  'Sisa ${SakuFormatters.rupiah((b.limitAmount - spent).clamp(0, double.infinity))} untuk bulan ini.',
              category: RupopiNotificationCategory.budgetAlert,
              createdAt: now,
              action: RupopiNotificationAction.openBudgets,
              actionLabel: 'Cek Budget',
              isUrgent: false,
              isLiveComputed: true,
            ),
          );
        }
      }
    }

    // 3. Overdue & upcoming bills (within 5 days)
    if (preferences.enabled && preferences.billReminders) {
      for (final item in billsDebts) {
        if (item.status == SettlementStatus.paid) continue;
        final days = item.dueDate
            .difference(DateTime(now.year, now.month, now.day))
            .inDays;
        if (days <= 5) {
          addItem(
            NotificationItemModel(
              id: 'bill_due_${item.id}',
              title: days < 0
                  ? '${item.title} terlambat ${days.abs()} hari'
                  : days == 0
                      ? '${item.title} jatuh tempo hari ini'
                      : '${item.title} jatuh tempo $days hari lagi',
              body:
                  '${item.counterparty} - ${SakuFormatters.rupiah(item.remainingAmount)}',
              category: RupopiNotificationCategory.billDue,
              createdAt: now,
              action: RupopiNotificationAction.openBills,
              actionLabel: 'Lihat Tagihan',
              isUrgent: days <= 1,
              isLiveComputed: true,
            ),
          );
        }
      }
    }

    // 4. Savings goals nearing deadline (<= 7 days)
    if (preferences.enabled && preferences.paydaySavingsReminder) {
      for (final g in savingsGoals) {
        if (g.isCompleted || g.deadline == null) continue;
        final daysLeft = g.deadline!.difference(now).inDays;
        if (daysLeft <= 7) {
          addItem(
            NotificationItemModel(
              id: 'savings_due_${g.id}',
              title: daysLeft < 0
                  ? 'Tenggat tabungan ${g.title} terlewat'
                  : 'Target ${g.title} tinggal ${daysLeft == 0 ? 'hari ini' : '$daysLeft hari'}',
              body:
                  'Terkumpul ${SakuFormatters.rupiah(g.currentAmount)} dari ${SakuFormatters.rupiah(g.targetAmount)}.',
              category: RupopiNotificationCategory.savingsPayday,
              createdAt: now,
              action: RupopiNotificationAction.openSavings,
              actionLabel: 'Setor',
              isUrgent: daysLeft <= 2,
              isLiveComputed: true,
            ),
          );
        }
      }
    }

    // 5. Weekly Check-in insight
    if (preferences.enabled &&
        preferences.weeklyCheckIn &&
        weeklyInsight != null) {
      addItem(
        NotificationItemModel(
          id: 'weekly_checkin_${weeklyInsight.weekKey}',
          title: 'Check-in mingguan siap ditinjau',
          body: weeklyInsight.headline.isNotEmpty
              ? weeklyInsight.headline
              : 'Pengeluaran ${weeklyInsight.categoryLabel} minggu ini berubah ${SakuFormatters.rupiah(weeklyInsight.deltaAmount.abs())}.',
          category: RupopiNotificationCategory.weeklyCheckIn,
          createdAt: now,
          action: RupopiNotificationAction.openInsight,
          actionLabel: 'Lihat Insight',
          isUrgent: false,
          isLiveComputed: true,
        ),
      );
    }

    // 6. Custom reminders due soon (within next 24h or repeating today)
    if (preferences.enabled) {
      for (final reminder in customReminders) {
        if (!reminder.isEnabled) continue;
        final diff = reminder.scheduledAt.difference(now);
        final isUpcomingSoon =
            reminder.repeatDaily || (diff.inMinutes >= -60 && diff.inHours <= 24);
        if (isUpcomingSoon) {
          final hh = reminder.scheduledAt.hour.toString().padLeft(2, '0');
          final mm = reminder.scheduledAt.minute.toString().padLeft(2, '0');
          addItem(
            NotificationItemModel(
              id: 'custom_due_${reminder.id}_$todayKey',
              title: reminder.title,
              body: reminder.note.trim().isNotEmpty
                  ? '${reminder.note.trim()} (Pukul $hh:$mm)'
                  : reminder.repeatDaily
                      ? 'Pengingat harian pukul $hh:$mm'
                      : 'Dijadwalkan pukul $hh:$mm',
              category: RupopiNotificationCategory.customReminder,
              createdAt: reminder.scheduledAt,
              action: RupopiNotificationAction.openQuickRecord,
              actionLabel: 'Catat',
              isUrgent: false,
              isLiveComputed: true,
            ),
          );
        }
      }
    }

    // 7. Persisted real-time notification history (newest first)
    final sortedHistory = [...historyItems]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    for (final h in sortedHistory) {
      addItem(h);
    }

    items.sort((a, b) {
      if (a.isRead != b.isRead) return a.isRead ? 1 : -1;
      if (a.isUrgent != b.isUrgent) return a.isUrgent ? -1 : 1;
      return b.createdAt.compareTo(a.createdAt);
    });

    return items;
  }
}
