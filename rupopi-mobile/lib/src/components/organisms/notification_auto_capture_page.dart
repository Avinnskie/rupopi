import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/data/transaction_model.dart';
import 'package:sakuflow/src/lib/app_platform.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/bank_notification_parser.dart';
import 'package:sakuflow/src/lib/feature_environment.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/product_analytics.dart';

import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/auth_provider.dart';
import '../providers/feature_flag_provider.dart';
import '../providers/finance_provider.dart';

/// Halaman Auto-Catat Notifikasi Bank & E-Wallet (100% on-device Android).
/// Terhubung ke `RupopiFeature.notificationAutoCapture` (Rupopi Pro).
class NotificationAutoCapturePage extends StatefulWidget {
  const NotificationAutoCapturePage({super.key});

  static Future<void> open(BuildContext context) => SakuPage.open<void>(
    context,
    (_) => const NotificationAutoCapturePage(),
  );

  @override
  State<NotificationAutoCapturePage> createState() =>
      _NotificationAutoCapturePageState();
}

class _NotificationAutoCapturePageState
    extends State<NotificationAutoCapturePage>
    with WidgetsBindingObserver {
  static const _channel = MethodChannel('rupopi/notification_capture');

  bool _permissionGranted = false;
  bool _enabled = false;
  Set<String> _allowlist = Set<String>.from(
    BankNotificationParser.allowlistPackages,
  );
  List<CapturedNotificationDraft> _drafts = const [];
  bool _loading = true;

  bool get _isAndroidNative =>
      !AppPlatform.isWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadStatus();
    }
  }

  Future<void> _loadStatus() async {
    if (!_isAndroidNative) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>('getStatus');
      if (raw != null) {
        final queueJson = raw['queueJson'] as String? ?? '[]';
        final parsed = _decodeQueue(queueJson);
        final allow = (raw['allowlist'] as List?)?.whereType<String>().toSet();
        if (!mounted) return;
        setState(() {
          _permissionGranted = raw['permissionGranted'] as bool? ?? false;
          _enabled = raw['enabled'] as bool? ?? false;
          if (allow != null && allow.isNotEmpty) _allowlist = allow;
          _drafts = [
            ...parsed,
            ..._drafts.where((d) => d.isSimulated),
          ];
          _loading = false;
        });
        return;
      }
    } catch (_) {
      // Aman pada test/non-Android runtime.
    }
    if (mounted) setState(() => _loading = false);
  }

  List<CapturedNotificationDraft> _decodeQueue(String jsonStr) {
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is! List) return const [];
      final list = <CapturedNotificationDraft>[];
      for (final item in decoded) {
        if (item is! Map) continue;
        final draft = BankNotificationParser.parse(
          id: item['id'] as String?,
          packageName: item['packageName'] as String? ?? '',
          notifTitle: item['notifTitle'] as String? ?? '',
          notifBody: item['notifBody'] as String? ?? '',
          timestamp: DateTime.fromMillisecondsSinceEpoch(
            (item['timestamp'] as num?)?.toInt() ??
                DateTime.now().millisecondsSinceEpoch,
          ),
        );
        if (draft != null) list.add(draft);
      }
      return list;
    } catch (_) {
      return const [];
    }
  }

  Future<void> _toggleEnabled(bool value) async {
    setState(() => _enabled = value);
    if (_isAndroidNative) {
      try {
        await _channel.invokeMethod('setEnabled', {'enabled': value});
      } catch (_) {}
    }
  }

  Future<void> _toggleApp(String pkg) async {
    final next = Set<String>.from(_allowlist);
    if (next.contains(pkg)) {
      next.remove(pkg);
    } else {
      next.add(pkg);
    }
    setState(() => _allowlist = next);
    if (_isAndroidNative) {
      try {
        await _channel.invokeMethod('setAllowlist', {
          'packages': next.toList(),
        });
      } catch (_) {}
    }
  }

  Future<void> _openAccessSettings() async {
    if (!_isAndroidNative) return;
    try {
      await _channel.invokeMethod('openAccessSettings');
    } catch (_) {}
  }

  void _simulateSample({
    required String packageName,
    required String notifTitle,
    required String notifBody,
  }) {
    final draft = BankNotificationParser.parse(
      packageName: packageName,
      notifTitle: notifTitle,
      notifBody: notifBody,
      isSimulated: true,
    );
    if (draft == null) {
      SakuToast.show(
        context,
        title: 'Notifikasi diabaikan oleh filter privasi',
        subtitle: 'OTP, PIN, atau promo tidak pernah dicatat oleh Rupopi',
      );
      return;
    }
    setState(() => _drafts = [draft, ..._drafts]);
    SakuToast.show(
      context,
      title: 'Draf terdeteksi dari ${draft.sourceApp}',
      subtitle:
          '${draft.title} · ${SakuFormatters.rupiah(draft.amount)} siap dicatat',
    );
  }

  Future<void> _recordDraft(
    CapturedNotificationDraft draft,
    FinanceProvider finance,
  ) async {
    final wallet =
        finance.activeWallets.where((w) => !w.isFrozen).firstOrNull ??
        finance.wallets.firstOrNull;
    if (wallet == null) {
      SakuToast.warning(
        context,
        title: 'Belum ada dompet aktif',
        subtitle: 'Buat minimal satu dompet terlebih dahulu',
      );
      return;
    }
    await finance.addTransaction(
      walletId: wallet.id,
      title: draft.title,
      merchant: draft.merchant,
      categoryId: draft.categoryId,
      type: draft.type,
      amount: draft.amount,
      occurredAt: draft.capturedAt,
      recordingMethod: RecordingMethod.autoNotif,
      note: 'Auto-catat dari notifikasi ${draft.sourceApp}',
    );
    ProductAnalytics.instance.log(ProductEvent.notificationAutoCaptureSaved());
    await _dismissDraft(draft);
    if (!mounted) return;
    SakuToast.show(
      context,
      title: 'Tercatat ke ${wallet.name}',
      subtitle: '${draft.title} · ${SakuFormatters.rupiah(draft.amount)}',
    );
  }

  Future<void> _dismissDraft(CapturedNotificationDraft draft) async {
    setState(() {
      _drafts = _drafts.where((d) => d.id != draft.id).toList();
    });
    if (_isAndroidNative && !draft.isSimulated) {
      try {
        await _channel.invokeMethod('removeQueueItem', {'id': draft.id});
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceProvider>();
    final auth = context.watch<AuthProvider>();
    final flags = context.watch<FeatureFlagProvider?>();
    final access = (flags != null)
        ? flags.access(
            RupopiFeature.notificationAutoCapture,
            accountTier: auth.planTier,
          )
        : RupopiFeatureEnvironment.current.evaluate(
            RupopiFeature.notificationAutoCapture,
            tier: auth.planTier,
          );

    return SakuPage(
      title: 'Auto-Catat Notifikasi',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Banner privasi & status Pro
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: SakuColors.subtleSurface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: SakuColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: SakuColors.rupi.withValues(alpha: 0.24),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'RUPOPI PRO · ON-DEVICE',
                        style: TextStyle(
                          color: SakuColors.ink,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                    const Spacer(),
                    const Icon(
                      Icons.verified_user_outlined,
                      size: 18,
                      color: Color(0xFF157347),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'Baca notif bank & e-wallet otomatis tanpa kirim teks ke cloud',
                  style: TextStyle(
                    color: SakuColors.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  '100% diproses lokal di HP Android. Notifikasi OTP, PIN, promo, dan pesan pribadi otomatis ditolak dan tidak pernah disimpan.',
                  style: TextStyle(
                    color: SakuColors.inkMuted,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
                if (access.isLockedByPro) ...[
                  const SizedBox(height: 12),
                  PillButton(
                    label: 'Lihat Akses Rupopi Pro',
                    expand: true,
                    onPressed: () =>
                        ProFeatureGateSheet.show(context, access: access),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Kontrol izin & aktivasi Android
          if (_isAndroidNative) ...[
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
              decoration: BoxDecoration(
                color: SakuColors.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: SakuColors.border),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Aktifkan Auto-Catat',
                              style: TextStyle(
                                color: SakuColors.ink,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _permissionGranted
                                  ? 'Izin Akses Notifikasi Android sudah aktif'
                                  : 'Perlu izin Akses Notifikasi Android terlebih dahulu',
                              style: const TextStyle(
                                color: SakuColors.inkMuted,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch.adaptive(
                        value: _enabled && access.isAllowed,
                        activeThumbColor: SakuColors.onRupi,
                        activeTrackColor: SakuColors.lime,
                        onChanged: access.isAllowed
                            ? _toggleEnabled
                            : (_) => ProFeatureGateSheet.show(
                                context,
                                access: access,
                              ),
                      ),
                    ],
                  ),
                  if (!_permissionGranted) ...[
                    const SizedBox(height: 10),
                    PillButton(
                      label: 'Buka Pengaturan Akses Notifikasi',
                      variant: PillButtonVariant.light,
                      expand: true,
                      onPressed: _openAccessSettings,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: SakuColors.softSurface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: SakuColors.border),
              ),
              child: const Text(
                'Pembacaan notifikasi otomatis hanya tersedia di aplikasi Android native (iOS & web tidak mengizinkan pembacaan notifikasi aplikasi lain). Kamu tetap bisa menguji simulasi parser di bawah.',
                style: TextStyle(
                  color: SakuColors.inkSecondary,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Antrean draf terdeteksi
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Antrean Siap Catat',
                  style: TextStyle(
                    color: SakuColors.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (_drafts.isNotEmpty)
                Text(
                  '${_drafts.length} transaksi',
                  style: const TextStyle(
                    color: SakuColors.inkMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (_drafts.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: SakuColors.subtleSurface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: SakuColors.border),
              ),
              child: const Text(
                'Belum ada notifikasi transaksi baru. Coba tombol simulasi di bawah untuk melihat cara Rupopi mengenali pengeluaran, pemasukan, dan menolak OTP.',
                style: TextStyle(
                  color: SakuColors.inkMuted,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            )
          else
            for (final draft in _drafts) ...[
              _CapturedDraftCard(
                draft: draft,
                onRecord: () => _recordDraft(draft, finance),
                onDismiss: () => _dismissDraft(draft),
              ),
              const SizedBox(height: 8),
            ],
          const SizedBox(height: 20),

          // Simulasi pengujian cepat
          const Text(
            'Uji Cepat Parser Lokal',
            style: TextStyle(
              color: SakuColors.ink,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Simulasikan notifikasi bank untuk memastikan parsing nominal & filter anti-OTP bekerja akurat.',
            style: TextStyle(color: SakuColors.inkMuted, fontSize: 12),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _SimButton(
                label: 'QRIS BCA · Kopi Kenangan',
                onTap: () => _simulateSample(
                  packageName: 'com.bca.mybca.omni.android',
                  notifTitle: 'Pembayaran QRIS Berhasil',
                  notifBody:
                      'Pembayaran QRIS di Kopi Kenangan sebesar Rp 28.000 berhasil.',
                ),
              ),
              _SimButton(
                label: "Livin' · Dana Masuk",
                onTap: () => _simulateSample(
                  packageName: 'id.bmri.livin',
                  notifTitle: 'Transfer Masuk',
                  notifBody:
                      'Dana masuk sebesar Rp 1.500.000 dari PT Karya Bersama berhasil diterima.',
                ),
              ),
              _SimButton(
                label: 'GoPay · GoFood',
                onTap: () => _simulateSample(
                  packageName: 'com.gojek.gopay',
                  notifTitle: 'Transaksi Berhasil',
                  notifBody:
                      'Pembayaran di Warung Padang Sederhana sebesar Rp 42.500 via GoPay.',
                ),
              ),
              _SimButton(
                label: 'Uji Filter Anti-OTP',
                onTap: () => _simulateSample(
                  packageName: 'com.bca',
                  notifTitle: 'Kode Verifikasi',
                  notifBody:
                      'Kode OTP 482910 untuk transaksi Rp 500.000. Jangan berikan ke siapa pun.',
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Daftar Allowlist Bank & E-Wallet
          const Text(
            'Aplikasi Diizinkan (Allowlist)',
            style: TextStyle(
              color: SakuColors.ink,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final app in BankNotificationParser.supportedApps)
                FilterChip(
                  label: Text(app.label),
                  selected: _allowlist.contains(app.packageName),
                  onSelected: (_) => _toggleApp(app.packageName),
                  selectedColor: SakuColors.inkFill,
                  labelStyle: TextStyle(
                    color: _allowlist.contains(app.packageName)
                        ? Colors.white
                        : SakuColors.inkSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CapturedDraftCard extends StatelessWidget {
  const _CapturedDraftCard({
    required this.draft,
    required this.onRecord,
    required this.onDismiss,
  });

  final CapturedNotificationDraft draft;
  final VoidCallback onRecord;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final isIncome = draft.type == TransactionType.income;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: SakuColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: SakuColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: isIncome
                        ? const Color(0xFFE5F6ED)
                        : SakuColors.softSurface,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${draft.sourceApp} · ${isIncome ? "Masuk" : "Keluar"}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isIncome
                          ? const Color(0xFF157347)
                          : SakuColors.inkSecondary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${isIncome ? "+" : "-"}${SakuFormatters.rupiah(draft.amount)}',
                maxLines: 1,
                style: TextStyle(
                  color: isIncome ? const Color(0xFF157347) : SakuColors.ink,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            draft.title,
            style: const TextStyle(
              color: SakuColors.ink,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: PillButton(
                  label: 'Catat Sekarang',
                  expand: true,
                  onPressed: onRecord,
                ),
              ),
              const SizedBox(width: 8),
              PillButton(
                label: 'Abaikan',
                variant: PillButtonVariant.light,
                onPressed: onDismiss,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SimButton extends StatelessWidget {
  const _SimButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return BouncyTap(
      scaleDown: 0.96,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: SakuColors.subtleSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: SakuColors.border),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: SakuColors.ink,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
