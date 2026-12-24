import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

import '../atoms/index.dart';
import '../providers/auth_provider.dart';
import '../providers/finance_provider.dart';
import 'notification_center_sheet.dart';

class AuthSyncSheet extends StatefulWidget {
  const AuthSyncSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakuColors.lightSheet,
      builder: (_) => const AuthSyncSheet(),
    );
  }

  @override
  State<AuthSyncSheet> createState() => _AuthSyncSheetState();
}

class _AuthSyncSheetState extends State<AuthSyncSheet> {
  bool _isSignUp = false;
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  String? _nameError;
  String? _emailError;
  String? _passError;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final finance = context.watch<FinanceProvider>();

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          22 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SheetHandle(),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Akun & Firebase Cloud Sync',
                      style: TextStyle(
                        color: SakuColors.textOnLightPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  StatusBadge(
                    label: auth.isSignedInCloud ? 'Cloud Aktif' : 'Mode Lokal',
                    color: auth.isSignedInCloud
                        ? SakuColors.positive
                        : SakuColors.warning,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                auth.syncStatusLabel,
                style: const TextStyle(
                  color: SakuColors.textOnLightMuted,
                  fontSize: 12.5,
                ),
              ),
              const SizedBox(height: 16),
              if (auth.isSignedInCloud) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: SakuColors.lightSoftSurface,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.cloud_done_rounded,
                        color: SakuColors.positive,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              auth.displayName,
                              style: const TextStyle(
                                color: SakuColors.textOnLightPrimary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              auth.user?.email ?? '-',
                              style: const TextStyle(
                                color: SakuColors.textOnLightMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: PillButton(
                        label: 'Sinkronkan',
                        icon: Icons.sync_rounded,
                        variant: PillButtonVariant.darkSolid,
                        isLoading: finance.isSyncing,
                        onPressed: () => finance.syncNow(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: PillButton(
                        label: 'Keluar',
                        icon: Icons.logout_rounded,
                        variant: PillButtonVariant.danger,
                        onPressed: () async {
                          await auth.signOut();
                          await finance.initialize();
                        },
                      ),
                    ),
                  ],
                ),
              ] else ...[
                if (!auth.isFirebaseReady)
                  Container(
                    padding: const EdgeInsets.all(13),
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: SakuColors.cardBlue.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: SakuColors.cardBlueDeep,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Saat ini aplikasi berjalan di Mode Offline/Demo lokal. Lengkapi konfigurasi Firebase (firebase_options.dart, google-services.json & GoogleService-Info.plist) untuk mengaktifkan login & sinkronisasi Cloud Firestore.',
                            style: TextStyle(
                              color: SakuColors.textOnLightPrimary,
                              fontSize: 12,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Google Sign-In Button
                PillButton(
                  label: 'Lanjutkan dengan Google',
                  icon: Icons.g_mobiledata_rounded,
                  variant: PillButtonVariant.light,
                  expand: true,
                  isLoading: auth.isLoading,
                  onPressed: () async {
                    final ok = await auth.signInWithGoogle();
                    if (ok && context.mounted) {
                      await finance.initialize();
                      if (context.mounted) Navigator.of(context).pop();
                    }
                  },
                ),
                const SizedBox(height: 14),
                const Row(
                  children: [
                    Expanded(child: Divider(color: SakuColors.lightBorder)),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        'atau gunakan email',
                        style: TextStyle(
                          color: SakuColors.textOnLightMuted,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Expanded(child: Divider(color: SakuColors.lightBorder)),
                  ],
                ),
                const SizedBox(height: 14),
                SegmentedPill<bool>(
                  selected: _isSignUp,
                  onChanged: (v) {
                    auth.clearError();
                    setState(() => _isSignUp = v);
                  },
                  items: const [
                    (value: false, label: 'Masuk'),
                    (value: true, label: 'Daftar Baru'),
                  ],
                ),
                const SizedBox(height: 14),
                if (_isSignUp) ...[
                  AppTextField(
                    controller: _nameCtrl,
                    label: 'Nama Lengkap',
                    hint: 'Avinn Pratama',
                    prefixIcon: Icons.person_outline_rounded,
                    errorText: _nameError,
                    onChanged: (_) {
                      if (_nameError != null) {
                        setState(() => _nameError = null);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                ],
                AppTextField(
                  controller: _emailCtrl,
                  label: 'Email',
                  hint: 'nama@email.com',
                  prefixIcon: Icons.email_outlined,
                  keyboardType: TextInputType.emailAddress,
                  errorText: _emailError,
                  onChanged: (_) {
                    if (_emailError != null) {
                      setState(() => _emailError = null);
                    }
                  },
                ),
                const SizedBox(height: 12),
                AppTextField(
                  controller: _passCtrl,
                  label: 'Kata Sandi',
                  hint: 'Minimal 6 karakter',
                  prefixIcon: Icons.lock_outline_rounded,
                  obscureText: true,
                  errorText: _passError,
                  onChanged: (_) {
                    if (_passError != null) {
                      setState(() => _passError = null);
                    }
                  },
                ),
                if (auth.errorMessage != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    auth.errorMessage!,
                    style: const TextStyle(
                      color: SakuColors.danger,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                PillButton(
                  label: _isSignUp ? 'Daftar dengan Email' : 'Masuk dengan Email',
                  icon: Icons.cloud_upload_rounded,
                  variant: PillButtonVariant.darkSolid,
                  expand: true,
                  isLoading: auth.isLoading,
                  onPressed: () async {
                    final missingName =
                        _isSignUp && _nameCtrl.text.trim().isEmpty;
                    final missingEmail = _emailCtrl.text.trim().isEmpty;
                    final missingPass = _passCtrl.text.isEmpty;
                    if (missingName || missingEmail || missingPass) {
                      setState(() {
                        _nameError =
                            missingName ? 'Nama lengkap perlu diisi' : null;
                        _emailError =
                            missingEmail ? 'Email perlu diisi' : null;
                        _passError =
                            missingPass ? 'Kata sandi perlu diisi' : null;
                      });
                      SakuToast.warning(
                        context,
                        title: 'Lengkapi data akun',
                        subtitle:
                            'Isi semua kolom wajib sebelum melanjutkan.',
                      );
                      return;
                    }
                    final ok = _isSignUp
                        ? await auth.signUpWithEmail(
                            fullName: _nameCtrl.text,
                            email: _emailCtrl.text,
                            password: _passCtrl.text,
                          )
                        : await auth.signInWithEmail(
                            email: _emailCtrl.text,
                            password: _passCtrl.text,
                          );
                    if (ok && context.mounted) {
                      await finance.initialize();
                      if (context.mounted) Navigator.of(context).pop();
                    }
                  },
                ),
                const SizedBox(height: 10),
                Center(
                  child: TextButton(
                    onPressed: () async {
                      await finance.resetDemoData();
                      if (context.mounted) {
                        Navigator.of(context).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Data demo berhasil direset.'),
                          ),
                        );
                      }
                    },
                    child: const Text(
                      'Reset Data Demo Lokal',
                      style: TextStyle(
                        color: SakuColors.textOnLightMuted,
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

class AlertsCenterSheet extends StatelessWidget {
  const AlertsCenterSheet({super.key});

  static Future<void> show(BuildContext context) {
    return NotificationCenterSheet.show(context);
  }

  @override
  Widget build(BuildContext context) {
    return const NotificationCenterSheet();
  }
}
