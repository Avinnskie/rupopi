import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/biometric_service.dart';
import 'package:sakuflow/src/lib/home_widget_sync_service.dart';

import '../atoms/index.dart';
import '../providers/index.dart';

/// Pengaturan kunci yang sudah aktif.
class AppLockSettingsSheet extends StatefulWidget {
  const AppLockSettingsSheet({
    super.key,
    required this.onChangePin,
    required this.onConfirmTurnOff,
    this.widgetSync,
  });

  final Future<bool> Function() onChangePin;

  /// Meminta PIN sekali lagi. `true` kalau cocok.
  final Future<bool> Function() onConfirmTurnOff;
  final HomeWidgetSyncService? widgetSync;

  static Future<void> show(
    BuildContext context, {
    required Future<bool> Function() onChangePin,
    required Future<bool> Function() onConfirmTurnOff,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakuColors.surface,
      builder: (_) => AppLockSettingsSheet(
        onChangePin: onChangePin,
        onConfirmTurnOff: onConfirmTurnOff,
      ),
    );
  }

  @override
  State<AppLockSettingsSheet> createState() => _AppLockSettingsSheetState();
}

class _AppLockSettingsSheetState extends State<AppLockSettingsSheet> {
  late final HomeWidgetSyncService _widgetSync =
      widget.widgetSync ?? HomeWidgetSyncService.instance;
  bool _hideOnWidget = false;

  @override
  void initState() {
    super.initState();
    unawaited(context.read<AppLockProvider>().refreshBiometricKind());
    unawaited(_loadWidgetSetting());
  }

  Future<void> _loadWidgetSetting() async {
    await _widgetSync.initialize();
    if (!mounted) return;
    setState(() => _hideOnWidget = _widgetSync.hideBalanceOnWidget);
  }

  Future<void> _setBiometric(bool value) async {
    final result =
        await context.read<AppLockProvider>().setBiometricEnabled(value);
    if (!mounted) return;
    if (result == BiometricResult.lockedOut ||
        result == BiometricResult.unavailable) {
      SakuToast.warning(
        context,
        title: 'Sensor belum bisa dipakai',
        subtitle: 'Periksa pengaturan sidik jari atau wajah di HP-mu.',
      );
    }
  }

  Future<void> _setHideOnWidget(bool value) async {
    setState(() => _hideOnWidget = value);
    await _widgetSync.setHideBalanceOnWidget(
      value,
      finance: context.read<FinanceProvider>(),
      userName: context.read<AuthProvider>().displayName,
    );
  }

  Future<void> _changePin() async {
    final changed = await widget.onChangePin();
    if (!mounted || !changed) return;
    SakuToast.show(
      context,
      title: 'PIN sudah diganti',
      icon: Icons.check_circle_outline_rounded,
    );
  }

  Future<void> _turnOff() async {
    final lock = context.read<AppLockProvider>();
    final navigator = Navigator.of(context);
    if (!await widget.onConfirmTurnOff()) return;
    if (mounted) {
      navigator.pop();
      SakuToast.show(
        context,
        title: 'Kunci aplikasi dimatikan',
        icon: Icons.lock_open_rounded,
      );
    }
    await lock.disable();
  }

  @override
  Widget build(BuildContext context) {
    final lock = context.watch<AppLockProvider>();
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SheetHandle(),
            const Text(
              'Kunci Aplikasi',
              style: TextStyle(
                color: SakuColors.ink,
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 18),
            const _GroupLabel('Kunci setelah ditinggal'),
            const SizedBox(height: 8),
            SegmentedPill<AppLockDelay>(
              items: [
                for (final delay in AppLockDelay.values)
                  (value: delay, label: delay.label),
              ],
              selected: lock.delay,
              onChanged: lock.setDelay,
            ),
            const SizedBox(height: 18),
            Container(
              decoration: BoxDecoration(
                color: SakuColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: SakuColors.border),
              ),
              child: Column(
                children: [
                  if (lock.biometricKind.isAvailable) ...[
                    _SwitchRow(
                      icon: Icons.fingerprint_rounded,
                      title: lock.biometricKind.label,
                      subtitle: 'Buka Rupopi tanpa mengetik PIN',
                      value: lock.canUseBiometric,
                      onChanged: _setBiometric,
                    ),
                    const _Hairline(),
                  ],
                  _SwitchRow(
                    icon: Icons.widgets_outlined,
                    title: 'Samarkan saldo di widget',
                    subtitle: _hideOnWidget
                        ? 'Angka di layar utama tersembunyi'
                        : 'Widget masih menampilkan saldomu',
                    value: _hideOnWidget,
                    onChanged: _setHideOnWidget,
                  ),
                  const _Hairline(),
                  _ActionRow(
                    icon: Icons.pin_outlined,
                    title: 'Ubah PIN',
                    onTap: _changePin,
                  ),
                  const _Hairline(),
                  _ActionRow(
                    icon: Icons.lock_open_rounded,
                    title: 'Matikan Kunci',
                    color: SakuColors.danger,
                    onTap: _turnOff,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        label,
        style: const TextStyle(
          color: SakuColors.inkMuted,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _Hairline extends StatelessWidget {
  const _Hairline();

  @override
  Widget build(BuildContext context) => const Divider(
        height: 1,
        indent: 48,
        endIndent: 16,
        color: SakuColors.border,
      );
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 9, 10, 9),
        child: Row(
          children: [
            Icon(icon, size: 19, color: SakuColors.inkSecondary),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: SakuColors.ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: SakuColors.inkMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Switch.adaptive(
              value: value,
              activeThumbColor: SakuColors.ink,
              activeTrackColor: SakuColors.lime,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.title,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Row(
          children: [
            Icon(icon, size: 19, color: color ?? SakuColors.inkSecondary),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: color ?? SakuColors.ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 19,
              color: SakuColors.inkMuted,
            ),
          ],
        ),
      ),
    );
  }
}
