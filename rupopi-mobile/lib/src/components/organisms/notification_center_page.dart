import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_platform.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/rupopi_assets.dart';

import '../../data/notification_model.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/notification_provider.dart';

enum NotificationCenterTab { inbox, settings }

/// Minimalist pure-white Notification Center & Smart Reminder Settings modal.
///
/// Combines:
/// 1. Live in-app notification inbox (daily no-log status, budget warnings,
///    upcoming/overdue bills, savings deadlines, weekly check-in, custom alerts)
/// 2. Granular notification settings (master switch, daily reminder time,
///    automatic category toggles, custom user reminders, and instant test push).
class NotificationCenterPage extends StatefulWidget {
  const NotificationCenterPage({
    super.key,
    this.initialTab = NotificationCenterTab.inbox,
    this.onAction,
  });

  final NotificationCenterTab initialTab;
  final ValueChanged<RupopiNotificationAction>? onAction;

  static Future<void> open(
    BuildContext context, {
    NotificationCenterTab initialTab = NotificationCenterTab.inbox,
    ValueChanged<RupopiNotificationAction>? onAction,
  }) => SakuPage.open<void>(
    context,
    (_) => NotificationCenterPage(initialTab: initialTab, onAction: onAction),
  );

  @override
  State<NotificationCenterPage> createState() => _NotificationCenterPageState();
}

class _NotificationCenterPageState extends State<NotificationCenterPage> {
  late NotificationCenterTab _tab;
  bool _sendingTest = false;

  @override
  void initState() {
    super.initState();
    // Pengingat butuh jadwal notifikasi HP, yang tidak ada di versi web.
    _tab = AppPlatform.isWeb ? NotificationCenterTab.inbox : widget.initialTab;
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

  Future<void> _createCustomReminder(NotificationProvider provider) async {
    final title = await SakuPage.open<String>(
      context,
      (_) => _CustomReminderPage(provider: provider),
    );
    if (title == null || !mounted) return;
    SakuToast.show(context, title: 'Pengingat dijadwalkan', subtitle: title);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotificationProvider>();
    final unread = provider.unreadCount;
    final isInbox = _tab == NotificationCenterTab.inbox;

    return SakuPage(
      title: 'Notifikasi',
      trailing: isInbox && unread > 0
          ? HeaderTextButton(
              label: 'Tandai dibaca',
              onTap: provider.markAllAsRead,
            )
          : null,
      header: AppPlatform.isWeb
          ? null
          : Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
              child: SegmentedPill<NotificationCenterTab>(
                selected: _tab,
                onChanged: (next) => setState(() => _tab = next),
                items: const [
                  (value: NotificationCenterTab.inbox, label: 'Notifikasi'),
                  (value: NotificationCenterTab.settings, label: 'Pengingat'),
                ],
                badges: {if (unread > 0) NotificationCenterTab.inbox: unread},
              ),
            ),
      child: isInbox
          ? _buildInboxTab(context, provider, provider.items)
          : _buildSettingsTab(context, provider),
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
                      AppPlatform.isWeb
                          ? 'Pengingat harian belum ada di versi web'
                          : prefs.activeSlots.isEmpty
                          ? 'Pengingat harian sedang dimatikan'
                          : 'Pengingat berikutnya '
                                '${provider.nextLogReminder ?? 'segera dijadwalkan'}',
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
                      color: SakuColors.inkFill,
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
                children: [
                  const RupiInteractiveMascot(
                    width: 78,
                    height: 68,
                    mood: RupiMood.proud,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Semua aman dan terpantau',
                    style: TextStyle(
                      color: SakuColors.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AppPlatform.isWeb
                        ? 'Tidak ada peringatan baru.'
                        : 'Tidak ada peringatan baru. Kamu bisa atur pengingat harian di tab Pengingat.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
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
                activeThumbColor: SakuColors.onRupi,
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
          'Pengingat otomatis',
          style: TextStyle(
            color: SakuColors.inkSecondary,
            fontSize: 13,
            fontWeight: FontWeight.w700,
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
                  for (final slot in ReminderSlot.values) ...[
                    _ReminderToggleRow(
                      title: slot.label,
                      subtitle: slot.hint,
                      value: prefs.timeOf(slot).isOn,
                      trailingChip: prefs.timeOf(slot).isOn
                          ? BouncyTap(
                              scaleDown: 0.94,
                              onTap: () => SakuPage.open<void>(
                                context,
                                (_) => _ReminderTimePage(slot),
                              ),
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
                                  prefs.timeOf(slot).label,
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
                        prefs.withTime(slot, prefs.timeOf(slot).switched(v)),
                      ),
                    ),
                    const Divider(
                      height: 1,
                      indent: 16,
                      color: SakuColors.border,
                    ),
                  ],
                  _ReminderToggleRow(
                    title: 'Jatuh Tempo Tagihan',
                    subtitle: 'Pengingat H-1 dan saat hari jatuh tempo',
                    value: prefs.billReminders,
                    onChanged: (v) => provider.updatePreferences(
                      prefs.copyWith(billReminders: v),
                    ),
                  ),
                  const Divider(
                    height: 1,
                    indent: 16,
                    color: SakuColors.border,
                  ),
                  _ReminderToggleRow(
                    title: 'Peringatan Budget',
                    subtitle: 'Beri tahu saat budget mencapai 80% dan 100%',
                    value: prefs.budgetAlerts,
                    onChanged: (v) => provider.updatePreferences(
                      prefs.copyWith(budgetAlerts: v),
                    ),
                  ),
                  const Divider(
                    height: 1,
                    indent: 16,
                    color: SakuColors.border,
                  ),
                  _ReminderToggleRow(
                    title: 'Check-in Mingguan',
                    subtitle: 'Ringkasan belanja tiap Minggu pukul 19:00',
                    value: prefs.weeklyCheckIn,
                    onChanged: (v) => provider.updatePreferences(
                      prefs.copyWith(weeklyCheckIn: v),
                    ),
                  ),
                  const Divider(
                    height: 1,
                    indent: 16,
                    color: SakuColors.border,
                  ),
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
                'Pengingat lainnya',
                style: TextStyle(
                  color: SakuColors.inkSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            BouncyTap(
              scaleDown: 0.94,
              onTap: () => _createCustomReminder(provider),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: SakuColors.inkFill,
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
                    onToggle: (v) =>
                        provider.toggleCustomReminder(customReminders[i].id, v),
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
        border: Border.all(color: SakuColors.warning.withValues(alpha: 0.25)),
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
                color: SakuColors.inkFill,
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
            activeThumbColor: SakuColors.onRupi,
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
            activeThumbColor: SakuColors.onRupi,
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

/// Mengatur jam satu pengingat. Dipilih langsung tersimpan.
class _ReminderTimePage extends StatelessWidget {
  const _ReminderTimePage(this.slot);

  final ReminderSlot slot;

  List<ReminderTime> get _choices => switch (slot) {
    ReminderSlot.morning => const [
      ReminderTime(6, 0),
      ReminderTime(6, 30),
      ReminderTime(7, 0),
      ReminderTime(8, 0),
    ],
    ReminderSlot.lunch => const [
      ReminderTime(12, 0),
      ReminderTime(12, 30),
      ReminderTime(13, 0),
      ReminderTime(13, 30),
    ],
    ReminderSlot.afterWork => const [
      ReminderTime(16, 0),
      ReminderTime(17, 0),
      ReminderTime(17, 30),
      ReminderTime(18, 30),
    ],
    ReminderSlot.night => const [
      ReminderTime(19, 0),
      ReminderTime(20, 0),
      ReminderTime(21, 0),
      ReminderTime(22, 0),
    ],
  };

  Future<void> _save(BuildContext context, ReminderTime time) async {
    final provider = context.read<NotificationProvider>();
    await provider.updatePreferences(provider.preferences.withTime(slot, time));
    if (context.mounted) Navigator.of(context).pop();
  }

  Future<void> _pickOther(BuildContext context, ReminderTime current) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current.hour, minute: current.minute),
    );
    if (picked != null && context.mounted) {
      await _save(context, ReminderTime(picked.hour, picked.minute));
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = context
        .watch<NotificationProvider>()
        .preferences
        .timeOf(slot);
    final isCustom = !_choices.contains(current);

    return SakuPage(
      title: slot == ReminderSlot.night
          ? 'Jam Pengingat Harian'
          : 'Jam ${slot.label}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            switch (slot) {
              ReminderSlot.morning =>
                'Dilewati kalau kamu sudah mencatat sebelum jam ini.',
              ReminderSlot.lunch || ReminderSlot.afterWork =>
                'Dilewati kalau ada yang kamu catat dalam dua jam sebelumnya.',
              ReminderSlot.night =>
                'Hanya dikirim bila kamu belum mencatat transaksi hari itu.',
            },
            style: const TextStyle(
              color: SakuColors.inkMuted,
              fontSize: 14,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 20),
          FormGroup(
            indent: 16,
            children: [
              for (final time in _choices)
                _TimeRow(
                  label: time.label,
                  selected: time == current,
                  onTap: () => _save(context, time),
                ),
              _TimeRow(
                label: 'Pilih Jam Lain',
                value: isCustom ? current.label : null,
                selected: isCustom,
                onTap: () => _pickOther(context, current),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimeRow extends StatelessWidget {
  const _TimeRow({
    required this.label,
    required this.selected,
    required this.onTap,
    this.value,
  });

  final String label;
  final String? value;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: SakuColors.ink,
                  fontSize: 15,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (value != null) ...[
              Text(
                value!,
                style: const TextStyle(
                  color: SakuColors.inkMuted,
                  fontSize: 14,
                ),
              ),
              const SizedBox(width: 12),
            ],
            RadioMark(selected: selected),
          ],
        ),
      ),
    );
  }
}

/// Membuat pengingat sendiri. Mengembalikan judul dan jamnya setelah tersimpan.
class _CustomReminderPage extends StatefulWidget {
  const _CustomReminderPage({required this.provider});

  final NotificationProvider provider;

  @override
  State<_CustomReminderPage> createState() => _CustomReminderPageState();
}

class _CustomReminderPageState extends State<_CustomReminderPage> {
  final _titleCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  DateTime _scheduledAt = DateTime.now().add(const Duration(hours: 2));
  bool _repeatDaily = false;
  String? _titleError;
  String? _timeError;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  String get _timeLabel =>
      '${_scheduledAt.hour.toString().padLeft(2, '0')}:'
      '${_scheduledAt.minute.toString().padLeft(2, '0')}';

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _scheduledAt.isBefore(now) ? now : _scheduledAt,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _timeError = null;
      _scheduledAt = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _scheduledAt.hour,
        _scheduledAt.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_scheduledAt),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _timeError = null;
      _scheduledAt = DateTime(
        _scheduledAt.year,
        _scheduledAt.month,
        _scheduledAt.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  Future<void> _submit() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      setState(
        () => _titleError = 'Judul pengingat perlu diisi terlebih dahulu.',
      );
      SakuToast.warning(
        context,
        title: 'Judul pengingat perlu diisi',
        subtitle: 'Tulis hal yang ingin diingatkan Rupopi.',
      );
      return;
    }
    if (!_repeatDaily && !_scheduledAt.isAfter(DateTime.now())) {
      setState(() => _timeError = 'Pilih waktu yang belum lewat.');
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
      scheduledAt: _scheduledAt,
      repeatDaily: _repeatDaily,
    );
    if (mounted) Navigator.of(context).pop('$title ($_timeLabel)');
  }

  @override
  Widget build(BuildContext context) {
    return SakuPage(
      title: 'Pengingat Baru',
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FormValidationBanner(message: _timeError),
          PillButton(
            label: 'Simpan Pengingat',
            expand: true,
            onPressed: _submit,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(
            child: PageIntro(
              assetPath: RupopiAssets.featPengingat,
              title: 'Mau diingatkan apa?',
              subtitle: 'Arisan, transfer bulanan, atau sekadar cek saldo.',
            ),
          ),
          const SizedBox(height: 26),
          FormGroup(
            children: [
              FormTextRow(
                icon: Icons.title_rounded,
                label: 'Judul Pengingat',
                hint: 'Bayar uang kas',
                controller: _titleCtrl,
                errorText: _titleError,
                onChanged: () => setState(() => _titleError = null),
              ),
              FormTextRow(
                icon: Icons.notes_rounded,
                label: 'Catatan',
                hint: 'Opsional',
                controller: _noteCtrl,
              ),
            ],
          ),
          const SizedBox(height: 14),
          FormGroup(
            children: [
              if (!_repeatDaily)
                FormValueRow(
                  icon: Icons.calendar_today_outlined,
                  label: 'Tanggal',
                  value: SakuFormatters.shortDate(_scheduledAt),
                  onTap: _pickDate,
                ),
              FormValueRow(
                icon: Icons.schedule_rounded,
                label: 'Jam',
                value: _timeLabel,
                onTap: _pickTime,
              ),
              FormSwitchRow(
                icon: Icons.autorenew_rounded,
                title: 'Ulangi setiap hari',
                value: _repeatDaily,
                onChanged: (value) => setState(() {
                  _repeatDaily = value;
                  _timeError = null;
                }),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
