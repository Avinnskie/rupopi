import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/auth_validators.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/rupopi_avatar.dart';

import '../atoms/index.dart';
import '../molecules/index.dart';

/// Menyimpan nama dan foto. [avatarPath] kosong (`null`) berarti fotonya tidak
/// berubah, sedangkan teks kosong berarti dihapus.
typedef SaveIdentity =
    Future<bool> Function({required String name, String? avatarPath});

typedef ChangePassword =
    Future<bool> Function({
      required String currentPassword,
      required String newPassword,
      required String confirmPassword,
    });

/// Mengubah foto dan nama panggilan. Semuanya baru berlaku setelah disimpan.
class EditProfilePage extends StatefulWidget {
  const EditProfilePage({
    super.key,
    required this.initialName,
    this.initialAvatarPath,
    this.remotePhotoUrl,
    this.onPickFromGallery,
    this.onPickFromCamera,
    required this.onSave,
  });

  final String initialName;
  final String? initialAvatarPath;
  final String? remotePhotoUrl;

  /// Mengembalikan alamat foto, atau `null` kalau batal.
  final Future<String?> Function()? onPickFromGallery;
  final Future<String?> Function()? onPickFromCamera;
  final SaveIdentity onSave;

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  late final _nameCtrl = TextEditingController(text: widget.initialName);
  late String _avatarPath = widget.initialAvatarPath ?? '';
  String? _nameError;
  bool _isBusy = false;

  bool get _hasNewAvatar => _avatarPath != (widget.initialAvatarPath ?? '');
  bool get _hasNewName => _nameCtrl.text.trim() != widget.initialName.trim();
  bool get _hasChanges => _hasNewAvatar || _hasNewName;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _pick(Future<String?> Function() pick) async {
    final path = await pick();
    if (path == null || !mounted) return;
    setState(() => _avatarPath = path);
  }

  void _choose(String path) {
    HapticFeedback.selectionClick();
    setState(() => _avatarPath = path);
  }

  Future<void> _submit() async {
    // Tamu yang cuma mengganti foto tidak harus mengisi nama.
    final error = !_hasNewName
        ? null
        : _nameCtrl.text.trim().isEmpty
        ? 'Nama panggilan perlu diisi.'
        : AuthValidators.validateName(_nameCtrl.text);
    if (error != null) {
      setState(() => _nameError = error);
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _isBusy = true);
    final saved = await widget.onSave(
      name: _nameCtrl.text.trim(),
      avatarPath: _hasNewAvatar ? _avatarPath : null,
    );
    if (!mounted) return;
    setState(() => _isBusy = false);
    if (saved) Navigator.of(context).pop();
  }

  Future<void> _confirmLeave() async {
    final navigator = Navigator.of(context);
    final leaves = await confirmAction(
      context,
      title: 'Buang perubahan?',
      message: 'Foto atau nama yang baru belum disimpan.',
      actionLabel: 'Buang',
    );
    if (leaves) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final name = _nameCtrl.text.trim();
    return PopScope(
      canPop: !_hasChanges || _isBusy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: SakuPage(
        title: 'Edit Profil',
        footer: PillButton(
          label: 'Simpan',
          expand: true,
          isLoading: _isBusy,
          onPressed: _hasChanges ? _submit : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: UserAvatar(
                  key: ValueKey(_avatarPath),
                  displayName: name.isEmpty ? 'Tamu' : name,
                  localPhotoPath: _avatarPath,
                  remotePhotoUrl: widget.remotePhotoUrl,
                  size: 112,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (widget.onPickFromGallery != null)
                  _PhotoAction(
                    icon: Icons.photo_library_outlined,
                    label: 'Galeri',
                    onTap: () => _pick(widget.onPickFromGallery!),
                  ),
                if (widget.onPickFromCamera != null)
                  _PhotoAction(
                    icon: Icons.photo_camera_outlined,
                    label: 'Kamera',
                    onTap: () => _pick(widget.onPickFromCamera!),
                  ),
                if (_avatarPath.isNotEmpty)
                  _PhotoAction(
                    icon: Icons.close_rounded,
                    label: 'Hapus foto',
                    onTap: () => _choose(''),
                  ),
              ],
            ),
            const SizedBox(height: 26),
            FormGroup(
              children: [
                FormTextRow(
                  icon: Icons.person_outline_rounded,
                  label: 'Nama Panggilan',
                  hint: 'Mau dipanggil siapa?',
                  controller: _nameCtrl,
                  errorText: _nameError,
                  onChanged: () => setState(() => _nameError = null),
                  textCapitalization: TextCapitalization.words,
                ),
              ],
            ),
            const SizedBox(height: 26),
            const FieldLabel('Atau pakai karakter Rupopi'),
            _CharacterGrid(selected: _avatarPath, onSelected: _choose),
          ],
        ),
      ),
    );
  }
}

class _PhotoAction extends StatelessWidget {
  const _PhotoAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 17),
      label: Text(
        label,
        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: SakuColors.ink,
        backgroundColor: SakuColors.surface,
        side: const BorderSide(color: SakuColors.border),
        shape: const StadiumBorder(),
        minimumSize: const Size(44, 44),
        padding: const EdgeInsets.symmetric(horizontal: 15),
      ),
    );
  }
}

class _CharacterGrid extends StatelessWidget {
  const _CharacterGrid({required this.selected, required this.onSelected});

  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 5,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      children: [
        for (final character in RupopiAvatar.all)
          _character(character, isSelected: character.path == selected),
      ],
    );
  }

  Widget _character(RupopiAvatar character, {required bool isSelected}) {
    return Semantics(
      button: true,
      selected: isSelected,
      label: character.name,
      excludeSemantics: true,
      child: BouncyTap(
        scaleDown: 0.92,
        onTap: () => onSelected(character.path),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: EdgeInsets.all(isSelected ? 3 : 0),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: isSelected ? SakuColors.ink : Colors.transparent,
              width: 2,
            ),
          ),
          child: ClipOval(
            child: Image.asset(
              character.assetPath,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.medium,
            ),
          ),
        ),
      ),
    );
  }
}

/// Mengatur target pemasukan sebulan, dengan yang sudah masuk bulan ini
/// sebagai pembanding.
class IncomeTargetPage extends StatefulWidget {
  const IncomeTargetPage({
    super.key,
    required this.initialTarget,
    required this.incomeThisMonth,
    required this.onSave,
  });

  final double initialTarget;
  final double incomeThisMonth;
  final Future<bool> Function(double target) onSave;

  @override
  State<IncomeTargetPage> createState() => _IncomeTargetPageState();
}

class _IncomeTargetPageState extends State<IncomeTargetPage> {
  late final _targetCtrl = TextEditingController(
    text: widget.initialTarget > 0
        ? SakuFormatters.formatPlainNumber(widget.initialTarget)
        : '',
  );
  bool _isBusy = false;

  double get _target => SakuFormatters.parseRupiahInput(_targetCtrl.text);

  @override
  void dispose() {
    _targetCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _isBusy = true);
    final saved = await widget.onSave(_target);
    if (!mounted) return;
    setState(() => _isBusy = false);
    if (saved) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final income = widget.incomeThisMonth;
    final remaining = _target - income;
    return SakuPage(
      title: 'Target Pemasukan',
      footer: PillButton(
        label: _target > 0 || widget.initialTarget <= 0
            ? 'Simpan'
            : 'Hapus Target',
        expand: true,
        isLoading: _isBusy,
        onPressed: _target == widget.initialTarget ? null : _submit,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          AmountField(
            controller: _targetCtrl,
            label: 'Tiap bulan',
            autofocus: widget.initialTarget <= 0,
            onChanged: () => setState(() {}),
          ),
          const SizedBox(height: 28),
          FormGroup(
            indent: 16,
            children: [
              DetailRow(
                label: 'Sudah masuk bulan ini',
                value: SakuFormatters.rupiah(income),
                valueColor: income > 0 ? SakuColors.positive : SakuColors.ink,
              ),
              if (_target > 0)
                DetailRow(
                  label: remaining > 0 ? 'Masih kurang' : 'Lebih dari target',
                  value: SakuFormatters.rupiah(remaining.abs()),
                ),
            ],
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

  /// Kosong kalau belum ada yang dipilih.
  final int? selected;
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
                      ? SakuColors.inkFill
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

  final int? selected;

  static Future<int?> open(BuildContext context, {required int? selected}) =>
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
          const SizedBox(height: 16),
          const Text(
            'Di bulan yang lebih pendek, tanggal 29 sampai 31 dihitung di hari terakhirnya.',
            style: TextStyle(
              color: SakuColors.inkMuted,
              fontSize: 13,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

/// Mengganti kata sandi akun.
class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key, required this.onSave, this.onForgot});

  final ChangePassword onSave;

  /// Mengirim tautan reset ke email akun ini. `true` kalau terkirim.
  final Future<bool> Function()? onForgot;

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _obscure = true;
  bool _isBusy = false;

  /// Pesan ditampilkan di isian yang salah, bukan selalu di yang terakhir.
  String? _currentError;
  String? _newError;
  String? _confirmError;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _currentError = _currentCtrl.text.isEmpty
          ? 'Masukkan kata sandi saat ini.'
          : null;
      _newError = AuthValidators.validateSignUpPassword(_newCtrl.text);
      _confirmError = _newError == null
          ? AuthValidators.validateConfirmPassword(
              _newCtrl.text,
              _confirmCtrl.text,
            )
          : null;
    });
    if ((_currentError ?? _newError ?? _confirmError) != null) return;

    FocusManager.instance.primaryFocus?.unfocus();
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

  Future<void> _forgot() async {
    setState(() => _isBusy = true);
    final sent = await widget.onForgot!();
    if (!mounted) return;
    setState(() => _isBusy = false);
    if (sent) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return SakuPage(
      title: 'Ubah Kata Sandi',
      trailing: HeaderTextButton(
        label: _obscure ? 'Lihat' : 'Tutup',
        onTap: () => setState(() => _obscure = !_obscure),
      ),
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
            autofillHints: const [AutofillHints.password],
            errorText: _currentError,
            onChanged: (_) => setState(() => _currentError = null),
          ),
          if (widget.onForgot != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _isBusy ? null : _forgot,
                style: TextButton.styleFrom(
                  foregroundColor: SakuColors.inkSecondary,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  minimumSize: const Size(44, 44),
                ),
                child: const Text(
                  'Lupa? Kirim tautan ke email',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          const SizedBox(height: 10),
          AppTextField(
            controller: _newCtrl,
            label: 'Kata Sandi Baru',
            hint: 'Min. 8 karakter (huruf & angka)',
            prefixIcon: Icons.lock_reset_rounded,
            obscureText: _obscure,
            autofillHints: const [AutofillHints.newPassword],
            errorText: _newError,
            onChanged: (_) => setState(() => _newError = null),
          ),
          const SizedBox(height: 10),
          PasswordStrengthMeter(password: _newCtrl.text),
          const SizedBox(height: 18),
          AppTextField(
            controller: _confirmCtrl,
            label: 'Ulangi Kata Sandi Baru',
            prefixIcon: Icons.verified_user_outlined,
            obscureText: _obscure,
            autofillHints: const [AutofillHints.newPassword],
            errorText: _confirmError,
            onChanged: (_) => setState(() => _confirmError = null),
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
    this.contents = const [],
    required this.onDelete,
  });

  final bool needsPassword;

  /// Isi akun yang ikut hilang, misalnya ("Transaksi", 148).
  final List<(String label, int count)> contents;
  final Future<bool> Function({required String currentPassword}) onDelete;

  @override
  State<DeleteAccountPage> createState() => _DeleteAccountPageState();
}

class _DeleteAccountPageState extends State<DeleteAccountPage> {
  final _confirmCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _isBusy = false;

  bool get _isConfirmed =>
      _confirmCtrl.text.trim().toUpperCase() == 'HAPUS' &&
      (!widget.needsPassword || _passwordCtrl.text.isNotEmpty);

  @override
  void dispose() {
    _confirmCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusManager.instance.primaryFocus?.unfocus();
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
    final contents = widget.contents.where((c) => c.$2 > 0).toList();
    return SakuPage(
      title: 'Hapus Akun',
      footer: PillButton(
        label: 'Hapus Akun Permanen',
        icon: Icons.delete_outline_rounded,
        variant: PillButtonVariant.danger,
        expand: true,
        isLoading: _isBusy,
        onPressed: _isConfirmed ? _submit : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            contents.isEmpty
                ? 'Akun dan semua catatan di dalamnya dihapus permanen dan tidak bisa dikembalikan.'
                : 'Akun dan semua isinya dihapus permanen dan tidak bisa dikembalikan:',
            style: const TextStyle(
              color: SakuColors.inkSecondary,
              fontSize: 14.5,
              height: 1.5,
            ),
          ),
          if (contents.isNotEmpty) ...[
            const SizedBox(height: 16),
            FormGroup(
              indent: 16,
              children: [
                for (final (label, count) in contents)
                  DetailRow(
                    label: label,
                    value: SakuFormatters.formatPlainNumber(count),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 24),
          AppTextField(
            controller: _confirmCtrl,
            label: 'Ketik HAPUS untuk konfirmasi',
            hint: 'HAPUS',
            prefixIcon: Icons.warning_amber_rounded,
            onChanged: (_) => setState(() {}),
          ),
          if (widget.needsPassword) ...[
            const SizedBox(height: 18),
            AppTextField(
              controller: _passwordCtrl,
              label: 'Kata Sandi Akun',
              prefixIcon: Icons.lock_outline_rounded,
              obscureText: true,
              onChanged: (_) => setState(() {}),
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
