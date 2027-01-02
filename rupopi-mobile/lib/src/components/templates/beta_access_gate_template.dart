import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

import '../atoms/index.dart';
import '../providers/beta_access_provider.dart';

/// Layar gerbang akses closed beta ketika akun sudah masuk ke Firebase Auth
/// tetapi belum memiliki `/beta_access/{uid}` aktif atau perangkat berbeda.
class BetaAccessGateTemplate extends StatefulWidget {
  const BetaAccessGateTemplate({
    super.key,
    required this.status,
    required this.email,
    required this.isBusy,
    this.errorMessage,
    required this.onRedeemCode,
    required this.onTransferDevice,
    required this.onRetryCheck,
    required this.onSignOut,
  });

  final BetaAccessStatus status;
  final String? email;
  final bool isBusy;
  final String? errorMessage;
  final Future<void> Function(String code, bool researchConsent) onRedeemCode;
  final Future<void> Function() onTransferDevice;
  final Future<void> Function() onRetryCheck;
  final Future<void> Function() onSignOut;

  @override
  State<BetaAccessGateTemplate> createState() => _BetaAccessGateTemplateState();
}

class _BetaAccessGateTemplateState extends State<BetaAccessGateTemplate> {
  final TextEditingController _codeCtrl = TextEditingController();
  bool _researchConsent = true;

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (title, subtitle, mood) = switch (widget.status) {
      BetaAccessStatus.suspended => (
        'Akses beta ditangguhkan',
        'Akses akunmu sedang ditangguhkan sementara oleh tim Rupopi. Kursimu masih tersimpan selama peninjauan.',
        RupiMood.cautious,
      ),
      BetaAccessStatus.revoked => (
        'Akses beta dicabut',
        'Akun ini tidak lagi memiliki akses ke closed beta Rupopi. Kamu tetap bisa mengajukan penghapusan akun & data melalui www.rupopi.com/hapus-akun.',
        RupiMood.cautious,
      ),
      BetaAccessStatus.deviceMismatch => (
        'Akun aktif di perangkat lain',
        'Aktifkan sesi di perangkat ini untuk melanjutkan. Sesi sebelumnya akan kehilangan akses cloud.',
        RupiMood.shy,
      ),
      BetaAccessStatus.networkError => (
        'Belum bisa memeriksa akses beta',
        'Sambungan ke server terganggu. Periksa koneksi internetmu lalu coba lagi.',
        RupiMood.cautious,
      ),
      _ => (
        'Akses khusus peserta beta',
        'Rupopi sedang dalam uji coba terbatas untuk 20–30 peserta terpilih. Masukkan kode undangan sekali pakai dari emailmu untuk mulai.',
        RupiMood.happy,
      ),
    };

    return Scaffold(
      backgroundColor: SakuColors.canvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: RupiInteractiveMascot(
                      width: 88,
                      height: 88,
                      mood: mood,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: SakuColors.ink,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: SakuColors.inkSecondary,
                      fontSize: 14,
                      height: 1.5,
                    ),
                  ),
                  if (widget.email != null && widget.email!.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Masuk sebagai ${widget.email}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: SakuColors.inkMuted,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if (widget.errorMessage != null &&
                      widget.errorMessage!.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: SakuColors.pastelPeach,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        widget.errorMessage!,
                        style: const TextStyle(
                          color: SakuColors.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  if (widget.status == BetaAccessStatus.unapproved) ...[
                    AppTextField(
                      controller: _codeCtrl,
                      label: 'Kode Undangan Beta',
                      hint: 'Tempel kode dari email undanganmu',
                      textInputAction: TextInputAction.done,
                    ),
                    const SizedBox(height: 12),
                    CheckboxListTile(
                      value: _researchConsent,
                      onChanged: widget.isBusy
                          ? null
                          : (val) =>
                                setState(() => _researchConsent = val ?? false),
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: const Text(
                        'Izinkan analitik produk anonim (tanpa nominal, saldo, atau teks struk)',
                        style: TextStyle(
                          color: SakuColors.inkSecondary,
                          fontSize: 12.5,
                          height: 1.4,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    PillButton(
                      label: widget.isBusy
                          ? 'Mengaktifkan...'
                          : 'Aktifkan Undangan',
                      variant: PillButtonVariant.lime,
                      onPressed: widget.isBusy
                          ? null
                          : () => widget.onRedeemCode(
                              _codeCtrl.text,
                              _researchConsent,
                            ),
                    ),
                    const SizedBox(height: 10),
                    PillButton(
                      label: 'Salin Tautan Daftar Early Access',
                      variant: PillButtonVariant.light,
                      onPressed: () async {
                        await Clipboard.setData(
                          const ClipboardData(
                            text: 'https://www.rupopi.com/early-access/',
                          ),
                        );
                        if (!context.mounted) return;
                        SakuToast.show(
                          context,
                          title: 'Tautan disalin',
                          subtitle: 'www.rupopi.com/early-access',
                        );
                      },
                    ),
                  ] else if (widget.status ==
                      BetaAccessStatus.deviceMismatch) ...[
                    PillButton(
                      label: widget.isBusy
                          ? 'Memindahkan...'
                          : 'Pindahkan Akses ke Perangkat Ini',
                      variant: PillButtonVariant.lime,
                      onPressed: widget.isBusy ? null : widget.onTransferDevice,
                    ),
                    const SizedBox(height: 10),
                    PillButton(
                      label: 'Cek Ulang Status',
                      variant: PillButtonVariant.light,
                      onPressed: widget.isBusy ? null : widget.onRetryCheck,
                    ),
                  ] else if (widget.status == BetaAccessStatus.revoked ||
                      widget.status == BetaAccessStatus.suspended) ...[
                    PillButton(
                      label: 'Salin Tautan Penghapusan Data',
                      variant: PillButtonVariant.light,
                      onPressed: () async {
                        await Clipboard.setData(
                          const ClipboardData(
                            text: 'https://www.rupopi.com/hapus-akun/',
                          ),
                        );
                        if (!context.mounted) return;
                        SakuToast.show(
                          context,
                          title: 'Tautan disalin',
                          subtitle: 'www.rupopi.com/hapus-akun',
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    PillButton(
                      label: 'Cek Ulang Status',
                      variant: PillButtonVariant.light,
                      onPressed: widget.isBusy ? null : widget.onRetryCheck,
                    ),
                  ] else ...[
                    PillButton(
                      label: 'Coba Lagi',
                      variant: PillButtonVariant.lime,
                      onPressed: widget.isBusy ? null : widget.onRetryCheck,
                    ),
                  ],
                  const SizedBox(height: 14),
                  TextButton(
                    onPressed: widget.isBusy ? null : widget.onSignOut,
                    child: const Text(
                      'Keluar Akun',
                      style: TextStyle(
                        color: SakuColors.inkMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
