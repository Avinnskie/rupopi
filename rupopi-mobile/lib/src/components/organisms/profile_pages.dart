import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/auth_validators.dart';
import 'package:sakuflow/src/lib/formatters.dart';

import '../atoms/index.dart';
import '../molecules/index.dart';

typedef UpdateProfile =
    Future<bool> Function({
      required String fullName,
      required double monthlyIncomeTarget,
      required int allowanceCycleDay,
    });

typedef ChangePassword =
    Future<bool> Function({
      required String currentPassword,
      required String newPassword,
      required String confirmPassword,
    });

/// Memilih, memotret, atau menghapus foto profil.
class ProfilePhotoPage extends StatelessWidget {
  const ProfilePhotoPage({
    super.key,
    required this.displayName,
    this.localPhotoPath,
    this.remotePhotoUrl,
    this.onPickFromGallery,
    this.onPickFromCamera,
    this.onRemove,
  });

  final String displayName;
  final String? localPhotoPath;
  final String? remotePhotoUrl;
  final VoidCallback? onPickFromGallery;
  final VoidCallback? onPickFromCamera;

  /// Kosong kalau belum ada foto yang bisa dihapus.
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    void closeThen(VoidCallback action) {
      Navigator.of(context).pop();
      action();
    }

    return SakuPage(
      title: 'Foto Profil',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 16),
          Center(
            child: UserAvatar(
              displayName: displayName,
              localPhotoPath: localPhotoPath,
              remotePhotoUrl: remotePhotoUrl,
              size: 128,
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Fotonya tampil di profil dan beranda.',
            textAlign: TextAlign.center,
            style: TextStyle(color: SakuColors.inkMuted, fontSize: 13.5),
          ),
          const SizedBox(height: 28),
          FormGroup(
            children: [
              if (onPickFromGallery != null)
                _ActionRow(
                  icon: Icons.photo_library_outlined,
                  label: 'Pilih dari Galeri',
                  onTap: () => closeThen(onPickFromGallery!),
                ),
              if (onPickFromCamera != null)
                _ActionRow(
                  icon: Icons.photo_camera_outlined,
                  label: 'Ambil Foto dengan Kamera',
                  onTap: () => closeThen(onPickFromCamera!),
                ),
              if (onRemove != null)
                _ActionRow(
                  icon: Icons.delete_outline_rounded,
                  label: 'Hapus Foto Profil',
                  color: SakuColors.danger,
                  onTap: () => closeThen(onRemove!),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = SakuColors.ink,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 17, 14, 17),
        child: Row(
          children: [
            Icon(icon, size: 19, color: color),
            const SizedBox(width: 15),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: color == SakuColors.ink ? SakuColors.inkMuted : color,
            ),
          ],
        ),
      ),
    );
  }
}

/// Mengubah nama, target pemasukan, dan tanggal gajian.
class EditProfilePage extends StatefulWidget {
  const EditProfilePage({
    super.key,
    required this.initialName,
    required this.initialIncomeTarget,
    required this.initialCycleDay,
    required this.onSave,
    this.onChangePhoto,
  });

  final String initialName;
  final double initialIncomeTarget;
  final int initialCycleDay;
  final UpdateProfile onSave;
  final VoidCallback? onChangePhoto;

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  late final _nameCtrl = TextEditingController(text: widget.initialName);
  late final _incomeCtrl = TextEditingController(
    text: widget.initialIncomeTarget > 0
        ? SakuFormatters.formatPlainNumber(widget.initialIncomeTarget)
        : '',
  );
  late int _cycleDay = widget.initialCycleDay;
  String? _nameError;
  bool _isBusy = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _incomeCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_nameCtrl.text.trim().isEmpty) {
      setState(() => _nameError = 'Nama panggilan perlu diisi');
      SakuToast.warning(
        context,
        title: 'Nama panggilan perlu diisi',
        subtitle: 'Masukkan nama panggilanmu terlebih dahulu.',
      );
      return;
    }
    setState(() => _isBusy = true);
    final saved = await widget.onSave(
      fullName: _nameCtrl.text,
      monthlyIncomeTarget: SakuFormatters.parseRupiahInput(_incomeCtrl.text),
      allowanceCycleDay: _cycleDay,
    );
    if (!mounted) return;
    setState(() => _isBusy = false);
    if (saved) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return SakuPage(
      title: 'Edit Profil',
      trailing: widget.onChangePhoto == null
          ? null
          : HeaderTextButton(label: 'Foto', onTap: widget.onChangePhoto!),
      footer: PillButton(
        label: 'Simpan',
        expand: true,
        isLoading: _isBusy,
        onPressed: _submit,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FormGroup(
            children: [
              FormTextRow(
                icon: Icons.person_outline_rounded,
                label: 'Nama Panggilan',
                controller: _nameCtrl,
                errorText: _nameError,
                onChanged: () => setState(() => _nameError = null),
                textCapitalization: TextCapitalization.words,
              ),
              FormTextRow(
                icon: Icons.trending_up_rounded,
                label: 'Target Pemasukan Bulanan',
                hint: '0 (opsional)',
                controller: _incomeCtrl,
                isCurrency: true,
              ),
            ],
          ),
          const SizedBox(height: 28),
          FieldLabel(
            'Tanggal gajian atau kiriman',
            trailing: 'Tiap tanggal $_cycleDay',
          ),
          MonthDayGrid(
            selected: _cycleDay,
            onSelected: (day) => setState(() => _cycleDay = day),
          ),
        ],
      ),
    );
  }
}

/// Memilih satu tanggal yang berulang tiap bulan.
class MonthDayGrid extends StatelessWidget {
  const MonthDayGrid({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 7,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      mainAxisSpacing: 7,
      crossAxisSpacing: 7,
      children: [
        for (var day = 1; day <= 31; day++)
          Semantics(
            button: true,
            selected: day == selected,
            label: 'Tanggal $day',
            excludeSemantics: true,
            child: BouncyTap(
              scaleDown: 0.9,
              onTap: () {
                HapticFeedback.selectionClick();
                onSelected(day);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: day == selected
                      ? SakuColors.ink
                      : SakuColors.softSurface,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  '$day',
                  style: TextStyle(
                    color: day == selected ? Colors.white : SakuColors.ink,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Halaman pilih tanggal rutin, mengembalikan tanggalnya.
class MonthDayPage extends StatelessWidget {
  const MonthDayPage({super.key, required this.selected});

  final int selected;

  static Future<int?> open(BuildContext context, {required int selected}) =>
      SakuPage.open<int>(context, (_) => MonthDayPage(selected: selected));

  @override
  Widget build(BuildContext context) {
    return SakuPage(
      title: 'Pilih Tanggal Rutin',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Sesuaikan dengan tanggal gajian atau kirimanmu setiap bulan.',
            style: TextStyle(
              color: SakuColors.inkMuted,
              fontSize: 14,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 22),
          MonthDayGrid(
            selected: selected,
            onSelected: (day) => Navigator.of(context).pop(day),
          ),
        ],
      ),
    );
  }
}

/// Mengganti kata sandi akun.
class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key, required this.onSave});

  final ChangePassword onSave;

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _obscure = true;
  bool _isBusy = false;
  String? _error;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final error = _currentCtrl.text.isEmpty
        ? 'Masukkan kata sandi saat ini.'
        : AuthValidators.validateSignUpPassword(_newCtrl.text) ??
              AuthValidators.validateConfirmPassword(
                _newCtrl.text,
                _confirmCtrl.text,
              );
    if (error != null) {
      setState(() => _error = error);
      SakuToast.warning(context, title: 'Periksa kata sandi', subtitle: error);
      return;
    }
    setState(() => _isBusy = true);
    final saved = await widget.onSave(
      currentPassword: _currentCtrl.text,
      newPassword: _newCtrl.text,
      confirmPassword: _confirmCtrl.text,
    );
    if (!mounted) return;
    setState(() => _isBusy = false);
    if (saved) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    void clearError(String _) => setState(() => _error = null);
    return SakuPage(
      title: 'Ubah Kata Sandi',
      footer: PillButton(
        label: 'Perbarui Kata Sandi',
        expand: true,
        isLoading: _isBusy,
        onPressed: _submit,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            controller: _currentCtrl,
            label: 'Kata Sandi Saat Ini',
            prefixIcon: Icons.lock_outline_rounded,
            obscureText: _obscure,
            onChanged: clearError,
            suffixIcon: IconButton(
              tooltip: _obscure
                  ? 'Tampilkan kata sandi'
                  : 'Sembunyikan kata sandi',
              onPressed: () => setState(() => _obscure = !_obscure),
              icon: Icon(
                _obscure
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 19,
              ),
            ),
          ),
          const SizedBox(height: 18),
          AppTextField(
            controller: _newCtrl,
            label: 'Kata Sandi Baru',
            hint: 'Min. 8 karakter (huruf & angka)',
            prefixIcon: Icons.lock_reset_rounded,
            obscureText: _obscure,
            onChanged: clearError,
          ),
          const SizedBox(height: 10),
          PasswordStrengthMeter(password: _newCtrl.text),
          const SizedBox(height: 18),
          AppTextField(
            controller: _confirmCtrl,
            label: 'Ulangi Kata Sandi Baru',
            prefixIcon: Icons.verified_user_outlined,
            obscureText: _obscure,
            errorText: _error,
            onChanged: clearError,
          ),
        ],
      ),
    );
  }
}

/// Menghapus akun beserta semua datanya.
class DeleteAccountPage extends StatefulWidget {
  const DeleteAccountPage({
    super.key,
    required this.needsPassword,
    required this.onDelete,
  });

  final bool needsPassword;
  final Future<bool> Function({required String currentPassword}) onDelete;

  @override
  State<DeleteAccountPage> createState() => _DeleteAccountPageState();
}

class _DeleteAccountPageState extends State<DeleteAccountPage> {
  final _confirmCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  String? _error;
  bool _isBusy = false;

  @override
  void dispose() {
    _confirmCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  void _fail(String title, String message) {
    setState(() => _error = message);
    SakuToast.warning(context, title: title, subtitle: message);
  }

  Future<void> _submit() async {
    if (_confirmCtrl.text.trim().toUpperCase() != 'HAPUS') {
      _fail('Konfirmasi belum sesuai', 'Ketik kata HAPUS dengan benar.');
      return;
    }
    if (widget.needsPassword && _passwordCtrl.text.isEmpty) {
      _fail('Kata sandi perlu diisi', 'Kata sandi akun perlu diisi.');
      return;
    }
    setState(() => _isBusy = true);
    final deleted = await widget.onDelete(currentPassword: _passwordCtrl.text);
    if (!mounted) return;
    setState(() => _isBusy = false);
    // Setelah akun terhapus, pemanggilnya sudah menutup semua halaman.
    if (deleted && (ModalRoute.of(context)?.isCurrent ?? false)) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return SakuPage(
      title: 'Hapus Akun',
      footer: PillButton(
        label: 'Hapus Akun Permanen',
        icon: Icons.delete_outline_rounded,
        variant: PillButtonVariant.danger,
        expand: true,
        isLoading: _isBusy,
        onPressed: _submit,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Semua dompet, transaksi, tabungan, budget, dan tagihan di akun ini akan dihapus permanen dan tidak bisa dikembalikan.',
            style: TextStyle(
              color: SakuColors.inkSecondary,
              fontSize: 14.5,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 24),
          AppTextField(
            controller: _confirmCtrl,
            label: 'Ketik HAPUS untuk konfirmasi',
            hint: 'HAPUS',
            prefixIcon: Icons.warning_amber_rounded,
            errorText: _error,
            onChanged: (_) => setState(() => _error = null),
          ),
          if (widget.needsPassword) ...[
            const SizedBox(height: 18),
            AppTextField(
              controller: _passwordCtrl,
              label: 'Kata Sandi Akun',
              prefixIcon: Icons.lock_outline_rounded,
              obscureText: true,
            ),
          ],
        ],
      ),
    );
  }
}

/// Meminta tautan untuk membuat kata sandi baru lewat email.
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({
    super.key,
    required this.initialEmail,
    required this.onSend,
  });

  final String initialEmail;
  final Future<bool> Function(String email) onSend;

  static Future<void> open(
    BuildContext context, {
    required String initialEmail,
    required Future<bool> Function(String email) onSend,
  }) => SakuPage.open<void>(
    context,
    (_) => ForgotPasswordPage(initialEmail: initialEmail, onSend: onSend),
  );

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  late final _emailCtrl = TextEditingController(text: widget.initialEmail);
  String? _error;
  bool _isBusy = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final error = AuthValidators.validateEmail(_emailCtrl.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() => _isBusy = true);
    final sent = await widget.onSend(_emailCtrl.text);
    if (!mounted) return;
    setState(() => _isBusy = false);
    if (sent) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return SakuPage(
      title: 'Reset Kata Sandi',
      footer: PillButton(
        label: 'Kirim Tautan Reset',
        expand: true,
        isLoading: _isBusy,
        onPressed: _submit,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Masukkan email akun Rupopi-mu. Kami kirim tautan untuk membuat kata sandi baru.',
            style: TextStyle(
              color: SakuColors.inkSecondary,
              fontSize: 14.5,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 24),
          AppTextField(
            controller: _emailCtrl,
            label: 'Email Terdaftar',
            hint: 'nama@email.com',
            prefixIcon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
            errorText: _error,
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
          ),
        ],
      ),
    );
  }
}
