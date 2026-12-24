import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';

import '../../data/notification_model.dart';
import '../atoms/index.dart';
import '../providers/notification_provider.dart';

enum NotificationCenterTab { inbox, settings }

/// Minimalist pure-white Notification Center & Smart Reminder Settings modal.
///
/// Combines:
/// 1. Live in-app notification inbox (daily no-log status, budget warnings,
///    upcoming/overdue bills, savings deadlines, weekly check-in, custom alerts)
/// 2. Granular notification settings (master switch, daily reminder time,
///    automatic category toggles, custom user reminders, and instant test push).
class NotificationCenterSheet extends StatefulWidget {
  const NotificationCenterSheet({
    super.key,
    this.initialTab = NotificationCenterTab.inbox,
    this.onAction,
  });

  final NotificationCenterTab initialTab;
  final ValueChanged<RupopiNotificationAction>? onAction;

  static Future<void> show(
    BuildContext context, {
    NotificationCenterTab initialTab = NotificationCenterTab.inbox,
    ValueChanged<RupopiNotificationAction>? onAction,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakuColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => NotificationCenterSheet(
        initialTab: initialTab,
        onAction: onAction,
      ),
    );
  }

  @override
  State<NotificationCenterSheet> createState() =>
      _NotificationCenterSheetState();
}

class _NotificationCenterSheetState extends State<NotificationCenterSheet> {
  static const List<(int, int)> _quickReminderHours = [
    (19, 0),
    (20, 0),
    (21, 0),
    (22, 0),
  ];

  late NotificationCenterTab _tab;
  bool _sendingTest = false;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<NotificationProvider>().refreshPermissions();
    });
  }

  void _triggerAction(
    NotificationProvider provider,
    NotificationItemModel item,
  ) {
    provider.markAsRead(item.id);
    if (item.action == RupopiNotificationAction.none) return;
    Navigator.of(context).pop();
    widget.onAction?.call(item.action);
  }

  Future<void> _openDailyTimePicker(
    BuildContext context,
    NotificationProvider provider,
  ) async {
    final prefs = provider.preferences;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: SakuColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SheetHandle(),
              const Text(
                'Jam Pengingat Harian',
                style: TextStyle(
                  color: SakuColors.ink,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Hanya dikirim bila kamu belum mencatat transaksi hari itu.',
                style: TextStyle(
                  color: SakuColors.inkMuted,
                  fontSize: 12.5,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _quickReminderHours.map((slot) {
                  final (h, m) = slot;
                  final label =
                      '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
                  final selected =
                      prefs.dailyReminderHour == h &&
                      prefs.dailyReminderMinute == m;
                  return BouncyTap(
                    scaleDown: 0.94,
                    onTap: () async {
                      await provider.updatePreferences(
                        prefs.copyWith(
                          dailyReminderHour: h,
                          dailyReminderMinute: m,
                        ),
                      );
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: selected ? SakuColors.ink : SakuColors.softSurface,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        label,
                        style: TextStyle(
                          color: selected ? Colors.white : SakuColors.ink,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              PillButton(
                label: 'Pilih Jam Lain',
                variant: PillButtonVariant.light,
                expand: true,
                onPressed: () async {
                  Navigator.of(ctx).pop();
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay(
                      hour: prefs.dailyReminderHour,
                      minute: prefs.dailyReminderMinute,
                    ),
                  );
                  if (picked == null || !mounted) return;
                  await provider.updatePreferences(
                    prefs.copyWith(
                      dailyReminderHour: picked.hour,
                      dailyReminderMinute: picked.minute,
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openCreateCustomReminderSheet(
    BuildContext context,
    NotificationProvider provider,
  ) async {
    final createdTitle = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakuColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _CreateCustomReminderSheet(provider: provider),
    );
    if (createdTitle != null && mounted) {
      SakuToast.show(
        context,
        title: 'Pengingat dijadwalkan',
        subtitle: createdTitle,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotificationProvider>();
    final items = provider.items;
    final unread = provider.unreadCount;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.84;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SheetHandle(),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Notifikasi',
                      style: TextStyle(
                        color: SakuColors.ink,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.45,
                      ),
                    ),
                  ),
                  if (_tab == NotificationCenterTab.inbox && unread > 0)
                    TextButton(
                      onPressed: provider.markAllAsRead,
                      style: TextButton.styleFrom(
                        foregroundColor: SakuColors.inkSecondary,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        minimumSize: const Size(0, 34),
                      ),
                      child: const Text(
                        'Tandai dibaca',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              SegmentedPill<NotificationCenterTab>(
                selected: _tab,
                onChanged: (next) => setState(() => _tab = next),
                items: const [
                  (value: NotificationCenterTab.inbox, label: 'Notifikasi'),
                  (value: NotificationCenterTab.settings, label: 'Pengingat'),
                ],
                badges: {
                  if (unread > 0) NotificationCenterTab.inbox: unread,
                },
              ),
              const SizedBox(height: 14),
              Flexible(
                child: SingleChildScrollView(
                  child: _tab == NotificationCenterTab.inbox
                      ? _buildInboxTab(context, provider, items)
                      : _buildSettingsTab(context, provider),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInboxTab(
    BuildContext context,
    NotificationProvider provider,
    List<NotificationItemModel> items,
  ) {
    final prefs = provider.preferences;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Calm daily logging status banner
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: provider.hasLoggedToday
                ? SakuColors.pastelMint.withValues(alpha: 0.45)
                : SakuColors.softSurface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: provider.hasLoggedToday
                  ? SakuColors.positive.withValues(alpha: 0.18)
                  : SakuColors.border,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: provider.hasLoggedToday
                      ? SakuColors.positiveBright
                      : SakuColors.warning,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      provider.hasLoggedToday
                          ? 'Sudah mencatat hari ini'
                          : 'Belum ada catatan hari ini',
                      style: const TextStyle(
                        color: SakuColors.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      !prefs.enabled || !prefs.dailyNoLogReminder
                          ? 'Pengingat harian sedang dimatikan'
                          : provider.hasLoggedToday
                              ? 'Pengingat berikutnya besok pukul ${prefs.formattedDailyTime}'
                              : 'Pengingat otomatis pukul ${prefs.formattedDailyTime}',
                      style: const TextStyle(
                        color: SakuColors.inkMuted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              if (!provider.hasLoggedToday && widget.onAction != null) ...[
                const SizedBox(width: 8),
                BouncyTap(
                  scaleDown: 0.94,
                  onTap: () {
                    Navigator.of(context).pop();
                    widget.onAction?.call(
                      RupopiNotificationAction.openQuickRecord,
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: SakuColors.ink,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'Catat',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 30),
            child: Center(
              child: Column(
                children: const [
                  RupiInteractiveMascot(
                    width: 78,
                    height: 68,
                    mood: RupiMood.proud,
                  ),
                  SizedBox(height: 12),
                  Text(
                    'Semua aman dan terpantau',
                    style: TextStyle(
                      color: SakuColors.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Tidak ada peringatan baru. Kamu bisa atur pengingat harian di tab Pengingat.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: SakuColors.inkMuted,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          ...items.map(
            (item) => _NotificationInboxCard(
              item: item,
              onTap: () => _triggerAction(provider, item),
              onDismiss: () => provider.dismissItem(item.id),
            ),
          ),
      ],
    );
  }

  Widget _buildSettingsTab(
    BuildContext context,
    NotificationProvider provider,
  ) {
    final prefs = provider.preferences;
    final customReminders = provider.customReminders;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Master Switch Card
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
          decoration: BoxDecoration(
            color: SakuColors.subtleSurface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: SakuColors.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Aktifkan Notifikasi',
                      style: TextStyle(
                        color: SakuColors.ink,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      provider.settingsSummary,
                      style: const TextStyle(
                        color: SakuColors.inkMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: prefs.enabled,
                activeThumbColor: SakuColors.ink,
                activeTrackColor: SakuColors.lime,
                onChanged: (v) =>
                    provider.updatePreferences(prefs.copyWith(enabled: v)),
              ),
            ],
          ),
        ),
        if (provider.needsSystemSetup) ...[
          const SizedBox(height: 10),
          _PermissionActionBanner(
            title: !provider.permissionGranted
                ? 'Izin notifikasi HP belum aktif'
                : 'Izinkan jadwal tepat waktu',
            subtitle: !provider.permissionGranted
                ? 'Aktifkan notifikasi di pengaturan HP agar pengingat muncul di layar.'
                : 'Tanpa izin Alarm & pengingat, Android bisa menunda pengingat hingga 15-60 menit.',
            actionLabel: !provider.permissionGranted ? 'Buka' : 'Izinkan',
            onAction: () async {
              if (!provider.permissionGranted) {
                final granted = await provider.requestSystemPermission();
                if (!granted) {
                  await provider.openSystemNotificationSettings();
                }
              } else {
                await provider.requestExactAlarmPermission();
              }
            },
          ),
        ],
        const SizedBox(height: 16),

        const Text(
          'PENGINGAT OTOMATIS',
          style: TextStyle(
            color: SakuColors.inkMuted,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 8),

        AnimatedOpacity(
          duration: const Duration(milliseconds: 180),
          opacity: prefs.enabled ? 1.0 : 0.45,
          child: IgnorePointer(
            ignoring: !prefs.enabled,
            child: Container(
              decoration: BoxDecoration(
                color: SakuColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: SakuColors.border),
              ),
              child: Column(
                children: [
                  _ReminderToggleRow(
                    title: 'Pengingat Catat Harian',
                    subtitle: 'Ingatkan bila hari ini belum ada catatan',
                    value: prefs.dailyNoLogReminder,
                    trailingChip: prefs.dailyNoLogReminder
                        ? BouncyTap(
                            scaleDown: 0.94,
                            onTap: () => _openDailyTimePicker(context, provider),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: SakuColors.limeSoft,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                prefs.formattedDailyTime,
                                style: const TextStyle(
                                  color: SakuColors.ink,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          )
                        : null,
                    onChanged: (v) => provider.updatePreferences(
                      prefs.copyWith(dailyNoLogReminder: v),
                    ),
                  ),
                  const Divider(height: 1, indent: 16, color: SakuColors.border),
                  _ReminderToggleRow(
                    title: 'Jatuh Tempo Tagihan',
                    subtitle: 'Pengingat H-1 dan saat hari jatuh tempo',
                    value: prefs.billReminders,
                    onChanged: (v) => provider.updatePreferences(
                      prefs.copyWith(billReminders: v),
                    ),
                  ),
                  const Divider(height: 1, indent: 16, color: SakuColors.border),
                  _ReminderToggleRow(
                    title: 'Peringatan Budget',
                    subtitle: 'Beri tahu saat budget mencapai 80% dan 100%',
                    value: prefs.budgetAlerts,
                    onChanged: (v) => provider.updatePreferences(
                      prefs.copyWith(budgetAlerts: v),
                    ),
                  ),
                  const Divider(height: 1, indent: 16, color: SakuColors.border),
                  _ReminderToggleRow(
                    title: 'Check-in Mingguan',
                    subtitle: 'Ringkasan belanja tiap Minggu pukul 19:00',
                    value: prefs.weeklyCheckIn,
                    onChanged: (v) => provider.updatePreferences(
                      prefs.copyWith(weeklyCheckIn: v),
                    ),
                  ),
                  const Divider(height: 1, indent: 16, color: SakuColors.border),
                  _ReminderToggleRow(
                    title: 'Gajian & Tabungan',
                    subtitle: 'Ingatkan sisihkan dana saat tanggal gajian',
                    value: prefs.paydaySavingsReminder,
                    onChanged: (v) => provider.updatePreferences(
                      prefs.copyWith(paydaySavingsReminder: v),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),

        // Custom Reminders Section ("digunakan ke hal lainnya")
        Row(
          children: [
            const Expanded(
              child: Text(
                'PENGINGAT LAINNYA',
                style: TextStyle(
                  color: SakuColors.inkMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            BouncyTap(
              scaleDown: 0.94,
              onTap: () => _openCreateCustomReminderSheet(context, provider),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: SakuColors.ink,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  'Tambah',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        if (customReminders.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            decoration: BoxDecoration(
              color: SakuColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: SakuColors.border),
            ),
            child: const Text(
              'Belum ada pengingat kustom. Tambahkan pengingat untuk arisan, bayar kos, atau jadwal keuangan lainnya.',
              style: TextStyle(
                color: SakuColors.inkMuted,
                fontSize: 12.5,
                height: 1.4,
              ),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: SakuColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: SakuColors.border),
            ),
            child: Column(
              children: [
                for (var i = 0; i < customReminders.length; i++) ...[
                  if (i > 0)
                    const Divider(
                      height: 1,
                      indent: 16,
                      color: SakuColors.border,
                    ),
                  _CustomReminderRow(
                    reminder: customReminders[i],
                    onToggle: (v) => provider.toggleCustomReminder(
                      customReminders[i].id,
                      v,
                    ),
                    onDelete: () =>
                        provider.deleteCustomReminder(customReminders[i].id),
                  ),
                ],
              ],
            ),
          ),

        const SizedBox(height: 18),
        PillButton(
          label: 'Kirim Uji Notifikasi',
          variant: PillButtonVariant.light,
          expand: true,
          isLoading: _sendingTest,
          onPressed: () async {
            setState(() => _sendingTest = true);
            try {
              final sent = await provider.sendTestNotification();
              if (!context.mounted) return;
              SakuToast.show(
                context,
                title: sent
                    ? 'Uji notifikasi terkirim'
                    : 'Notifikasi ditambahkan ke kotak masuk',
                subtitle: sent
                    ? 'Periksa banner notifikasi di perangkatmu'
                    : 'Aktifkan izin notifikasi di pengaturan HP untuk banner sistem',
              );
            } finally {
              if (mounted) setState(() => _sendingTest = false);
            }
          },
        ),
        const SizedBox(height: 6),
      ],
    );
  }
}

class _NotificationInboxCard extends StatelessWidget {
  const _NotificationInboxCard({
    required this.item,
    required this.onTap,
    required this.onDismiss,
  });

  final NotificationItemModel item;
  final VoidCallback onTap;
  final VoidCallback onDismiss;

  Color get _dotColor {
    if (item.isUrgent) return SakuColors.danger;
    if (!item.isRead) return SakuColors.limeDeep;
    return SakuColors.inkMuted.withValues(alpha: 0.4);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: item.isRead ? SakuColors.surface : SakuColors.subtleSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: item.isUrgent
              ? SakuColors.danger.withValues(alpha: 0.25)
              : SakuColors.border,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: _dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      item.category.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: SakuColors.inkMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: onDismiss,
                    behavior: HitTestBehavior.opaque,
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(
                        Icons.close_rounded,
                        size: 16,
                        color: SakuColors.inkMuted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                item.title,
                style: TextStyle(
                  color: SakuColors.ink,
                  fontSize: 13.5,
                  fontWeight: item.isRead ? FontWeight.w700 : FontWeight.w800,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                item.body,
                style: const TextStyle(
                  color: SakuColors.inkSecondary,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
              if (item.actionLabel != null &&
                  item.action != RupopiNotificationAction.none) ...[
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: SakuColors.surface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: SakuColors.border),
                    ),
                    child: Text(
                      item.actionLabel!,
                      style: const TextStyle(
                        color: SakuColors.ink,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PermissionActionBanner extends StatelessWidget {
  const _PermissionActionBanner({
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      decoration: BoxDecoration(
        color: SakuColors.pastelLemon.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: SakuColors.warning.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: SakuColors.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: SakuColors.inkSecondary,
                    fontSize: 11.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          BouncyTap(
            scaleDown: 0.94,
            onTap: onAction,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
              decoration: BoxDecoration(
                color: SakuColors.ink,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                actionLabel,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReminderToggleRow extends StatelessWidget {
  const _ReminderToggleRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.trailingChip,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Widget? trailingChip;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: SakuColors.ink,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: SakuColors.inkMuted,
                    fontSize: 11.5,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          if (trailingChip != null) ...[
            const SizedBox(width: 8),
            trailingChip!,
          ],
          const SizedBox(width: 4),
          Switch.adaptive(
            value: value,
            activeThumbColor: SakuColors.ink,
            activeTrackColor: SakuColors.lime,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _CustomReminderRow extends StatelessWidget {
  const _CustomReminderRow({
    required this.reminder,
    required this.onToggle,
    required this.onDelete,
  });

  final CustomReminderModel reminder;
  final ValueChanged<bool> onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final hh = reminder.scheduledAt.hour.toString().padLeft(2, '0');
    final mm = reminder.scheduledAt.minute.toString().padLeft(2, '0');
    final timeSummary = reminder.repeatDaily
        ? 'Setiap hari, $hh:$mm'
        : '${SakuFormatters.shortDate(reminder.scheduledAt)}, $hh:$mm';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  reminder.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: SakuColors.ink,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  reminder.note.isNotEmpty
                      ? '$timeSummary - ${reminder.note}'
                      : timeSummary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: SakuColors.inkMuted,
                    fontSize: 11.5,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: reminder.isEnabled,
            activeThumbColor: SakuColors.ink,
            activeTrackColor: SakuColors.lime,
            onChanged: onToggle,
          ),
          IconButton(
            onPressed: onDelete,
            tooltip: 'Hapus pengingat',
            icon: const Icon(
              Icons.delete_outline_rounded,
              size: 18,
              color: SakuColors.inkMuted,
            ),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

class _CreateCustomReminderSheet extends StatefulWidget {
  const _CreateCustomReminderSheet({required this.provider});

  final NotificationProvider provider;

  @override
  State<_CreateCustomReminderSheet> createState() =>
      _CreateCustomReminderSheetState();
}

class _CreateCustomReminderSheetState
    extends State<_CreateCustomReminderSheet> {
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();
  DateTime _selectedDate = DateTime.now().add(const Duration(hours: 2));
  bool _repeatDaily = false;
  String? _formError;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hh = _selectedDate.hour.toString().padLeft(2, '0');
    final mm = _selectedDate.minute.toString().padLeft(2, '0');
    final dateLabel = _repeatDaily
        ? 'Setiap hari, $hh:$mm'
        : '${SakuFormatters.shortDate(_selectedDate)}, $hh:$mm';

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          10,
          20,
          20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SheetHandle(),
              const Text(
                'Pengingat Baru',
                style: TextStyle(
                  color: SakuColors.ink,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.35,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Buat pengingat keuangan apa pun seperti arisan, transfer bulanan, atau cek saldo.',
                style: TextStyle(
                  color: SakuColors.inkMuted,
                  fontSize: 12.5,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 16),
              AppTextField(
                controller: _titleCtrl,
                label: 'Judul Pengingat',
                hint: 'Contoh: Bayar uang kas / Cek tagihan',
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _noteCtrl,
                label: 'Catatan (opsional)',
                hint: 'Contoh: Transfer Rp 150rb ke bendahara',
              ),
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(
                  color: SakuColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: SakuColors.border),
                ),
                child: Column(
                  children: [
                    InkWell(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(16),
                      ),
                      onTap: () async {
                        if (!_repeatDaily) {
                          final d = await showDatePicker(
                            context: context,
                            initialDate: _selectedDate,
                            firstDate: DateTime.now(),
                            lastDate: DateTime.now().add(
                              const Duration(days: 365),
                            ),
                          );
                          if (d != null && mounted) {
                            setState(() {
                              _selectedDate = DateTime(
                                d.year,
                                d.month,
                                d.day,
                                _selectedDate.hour,
                                _selectedDate.minute,
                              );
                            });
                          }
                        }
                        if (!context.mounted) return;
                        final t = await showTimePicker(
                          context: context,
                          initialTime: TimeOfDay(
                            hour: _selectedDate.hour,
                            minute: _selectedDate.minute,
                          ),
                        );
                        if (t != null && mounted) {
                          setState(() {
                            _selectedDate = DateTime(
                              _selectedDate.year,
                              _selectedDate.month,
                              _selectedDate.day,
                              t.hour,
                              t.minute,
                            );
                          });
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 13,
                        ),
                        child: Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Waktu Pengingat',
                                style: TextStyle(
                                  color: SakuColors.ink,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              dateLabel,
                              style: const TextStyle(
                                color: SakuColors.inkSecondary,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: SakuColors.inkMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Divider(height: 1, color: SakuColors.border),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Ulangi setiap hari',
                              style: TextStyle(
                                color: SakuColors.ink,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Switch.adaptive(
                            value: _repeatDaily,
                            activeThumbColor: SakuColors.ink,
                            activeTrackColor: SakuColors.lime,
                            onChanged: (v) => setState(() => _repeatDaily = v),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              FormValidationBanner(message: _formError),
              PillButton(
                label: 'Simpan Pengingat',
                variant: PillButtonVariant.darkSolid,
                expand: true,
                onPressed: () async {
                  final title = _titleCtrl.text.trim();
                  if (title.isEmpty) {
                    setState(
                      () => _formError =
                          'Judul pengingat perlu diisi terlebih dahulu.',
                    );
                    SakuToast.warning(
                      context,
                      title: 'Judul pengingat perlu diisi',
                      subtitle: 'Tulis hal yang ingin diingatkan Rupopi.',
                    );
                    return;
                  }
                  final target = _selectedDate;
                  if (!_repeatDaily && !target.isAfter(DateTime.now())) {
                    setState(
                      () => _formError =
                          'Pilih waktu pengingat yang masih di depan waktu sekarang.',
                    );
                    SakuToast.warning(
                      context,
                      title: 'Waktu pengingat sudah lewat',
                      subtitle: 'Pilih jam minimal 1 menit ke depan.',
                    );
                    return;
                  }
                  await widget.provider.addCustomReminder(
                    title: title,
                    note: _noteCtrl.text.trim(),
                    scheduledAt: target,
                    repeatDaily: _repeatDaily,
                  );
                  if (!context.mounted) return;
                  final hh = target.hour.toString().padLeft(2, '0');
                  final mm = target.minute.toString().padLeft(2, '0');
                  Navigator.of(context).pop('$title ($hh:$mm)');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
