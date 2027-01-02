import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/shared_wallet_model.dart';
import '../../data/shared_wallet_store.dart';
import '../../data/wallet_model.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/auth_provider.dart';
import '../providers/shared_wallet_provider.dart';
import 'shared_wallet_pages.dart';

const _bodyStyle = TextStyle(
  color: SakuColors.inkSecondary,
  fontSize: 14.5,
  height: 1.5,
  fontWeight: FontWeight.w500,
);

/// Yang terlihat dan tidak terlihat oleh anggota lain.
class _WhatOthersSee extends StatelessWidget {
  const _WhatOthersSee({required this.walletName});

  final String walletName;

  @override
  Widget build(BuildContext context) => Text(
    'Semua anggota bisa melihat saldo, catatan, dan nama di $walletName. '
    'Dompet pribadi masing-masing tetap tidak terlihat.',
    style: _bodyStyle.copyWith(color: SakuColors.inkMuted, fontSize: 13.5),
  );
}

/// Membuat dompet bersama baru, atau mengubah nama dan warnanya.
class SharedWalletFormPage extends StatefulWidget {
  const SharedWalletFormPage({super.key, this.wallet});

  final SharedWalletModel? wallet;

  static Future<void> open(BuildContext context, {SharedWalletModel? wallet}) =>
      SakuPage.open<void>(context, (_) => SharedWalletFormPage(wallet: wallet));

  @override
  State<SharedWalletFormPage> createState() => _SharedWalletFormPageState();
}

class _SharedWalletFormPageState extends State<SharedWalletFormPage> {
  late final _nameCtrl = TextEditingController(text: widget.wallet?.name);
  final _balanceCtrl = TextEditingController();
  late WalletCardTheme _theme = widget.wallet?.theme ?? WalletCardTheme.yellow;
  String? _nameError;
  String? _formError;
  bool _isSaving = false;

  bool get _isNew => widget.wallet == null;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _balanceCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'Nama dompet perlu diisi');
      return;
    }
    final shared = context.read<SharedWalletProvider>();
    final auth = context.read<AuthProvider>();
    setState(() {
      _isSaving = true;
      _formError = null;
    });
    try {
      final wallet = widget.wallet;
      if (wallet != null) {
        await shared.update(wallet.id, name: name, theme: _theme);
        if (mounted) Navigator.of(context).pop();
        return;
      }
      final created = await shared.create(
        name: name,
        theme: _theme,
        balance: SakuFormatters.parseRupiahInput(_balanceCtrl.text),
        myName: auth.displayName,
        myPhotoUrl: auth.remotePhotoUrl,
      );
      if (!mounted) return;
      // Halaman dompetnya ditaruh di bawah undangan, jadi tombol kembali
      // langsung sampai di dompet yang baru dibuat.
      final navigator = Navigator.of(context);
      navigator.pushReplacement<void, void>(
        MaterialPageRoute<void>(
          builder: (_) => SharedWalletPage(walletId: created.id),
        ),
      );
      navigator.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => SharedInvitePage(walletId: created.id),
        ),
      );
    } on SharedWalletFailure catch (failure) {
      if (mounted) setState(() => _formError = failure.message);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SakuPage(
      title: _isNew ? 'Dompet Bersama Baru' : 'Ubah Dompet',
      footer: PillButton(
        label: _isNew ? 'Buat dan Undang' : 'Simpan',
        expand: true,
        isLoading: _isSaving,
        onPressed: _isSaving ? null : _submit,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_formError != null) ...[
            FormValidationBanner(message: _formError),
            const SizedBox(height: 16),
          ],
          if (_isNew) ...[
            const SizedBox(height: 12),
            AmountField(
              controller: _balanceCtrl,
              label: 'Saldo awal',
              onChanged: () => setState(() {}),
            ),
            const SizedBox(height: 28),
          ],
          FormGroup(
            children: [
              FormTextRow(
                icon: Icons.groups_outlined,
                label: 'Nama Dompet',
                hint: 'Rumah tangga, liburan Bali...',
                controller: _nameCtrl,
                errorText: _nameError,
                onChanged: () => setState(() => _nameError = null),
                textCapitalization: TextCapitalization.words,
              ),
            ],
          ),
          const SizedBox(height: 26),
          const FieldLabel('Warna'),
          Wrap(
            children: [
              for (final theme in WalletCardTheme.values)
                ColorChoice(
                  colors: theme.gradient,
                  selected: _theme == theme,
                  onTap: () => setState(() => _theme = theme),
                ),
            ],
          ),
          if (_isNew) ...[
            const SizedBox(height: 26),
            const _WhatOthersSee(walletName: 'dompet ini'),
          ],
        ],
      ),
    );
  }
}

/// Kode sekali pakai untuk mengajak satu orang.
class SharedInvitePage extends StatefulWidget {
  const SharedInvitePage({super.key, required this.walletId});

  final String walletId;

  static Future<void> open(BuildContext context, String walletId) =>
      SakuPage.open<void>(context, (_) => SharedInvitePage(walletId: walletId));

  @override
  State<SharedInvitePage> createState() => _SharedInvitePageState();
}

class _SharedInvitePageState extends State<SharedInvitePage> {
  SharedInvite? _invite;
  String? _error;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _createCode());
  }

  Future<void> _createCode() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final invite = await context.read<SharedWalletProvider>().invite(
        widget.walletId,
      );
      if (mounted) setState(() => _invite = invite);
    } on SharedWalletFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _share(SharedInvite invite) async {
    final renderObject = context.findRenderObject();
    final origin = renderObject is RenderBox && renderObject.hasSize
        ? renderObject.localToGlobal(Offset.zero) & renderObject.size
        : null;
    await Share.share(
      'Yuk catat bareng di dompet "${invite.walletName}".\n\n'
      'Buka Rupopi, masuk ke tab Dompet, pilih "Gabung pakai kode", lalu isi:\n'
      '${invite.spaced}\n\n'
      'Kodenya berlaku 24 jam, khusus untuk kamu.',
      sharePositionOrigin: origin,
    );
  }

  Future<void> _copy(SharedInvite invite) async {
    await Clipboard.setData(ClipboardData(text: invite.spaced));
    if (!mounted) return;
    SakuToast.show(context, title: 'Kode disalin', subtitle: invite.spaced);
  }

  @override
  Widget build(BuildContext context) {
    final wallet = context.watch<SharedWalletProvider>().byId(widget.walletId);
    final invite = _invite;
    return SakuPage(
      title: 'Undang Orang',
      footer: invite == null || _isLoading
          ? null
          : PillButton(
              label: 'Bagikan Kode',
              icon: Icons.ios_share_rounded,
              expand: true,
              onPressed: () => _share(invite),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          const Center(
            child: RupiInteractiveMascot(
              width: 128,
              height: 112,
              mood: RupiMood.happy,
              enableSound: false,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Ajak satu orang ke ${wallet?.name ?? 'dompet ini'}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: SakuColors.ink,
              fontSize: 21,
              height: 1.2,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 22),
          if (_isLoading)
            const SizedBox(
              height: 84,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2.4)),
            )
          else if (_error != null) ...[
            FormValidationBanner(message: _error),
            const SizedBox(height: 14),
            PillButton(
              label: 'Coba Lagi',
              variant: PillButtonVariant.light,
              expand: true,
              onPressed: _createCode,
            ),
          ] else if (invite != null) ...[
            Semantics(
              button: true,
              label:
                  'Kode ${invite.code.split('').join(' ')}. Ketuk untuk '
                  'menyalin',
              excludeSemantics: true,
              child: InkWell(
                onTap: () => _copy(invite),
                borderRadius: BorderRadius.circular(22),
                child: Ink(
                  padding: const EdgeInsets.symmetric(
                    vertical: 22,
                    horizontal: 16,
                  ),
                  decoration: BoxDecoration(
                    color: SakuColors.rupiSoft,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Column(
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          invite.spaced,
                          style: const TextStyle(
                            color: SakuColors.ink,
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 2.5,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Ketuk untuk menyalin',
                        style: TextStyle(
                          color: SakuColors.inkSecondary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Berlaku 24 jam dan hanya bisa dipakai satu orang.',
              textAlign: TextAlign.center,
              style: _bodyStyle,
            ),
            const SizedBox(height: 4),
            Center(
              child: TextButton(
                onPressed: _createCode,
                child: const Text('Buat kode lain'),
              ),
            ),
            const SizedBox(height: 18),
            _WhatOthersSee(walletName: invite.walletName),
          ],
        ],
      ),
    );
  }
}

/// Masuk ke dompet orang lain memakai kode undangan.
class SharedJoinPage extends StatefulWidget {
  const SharedJoinPage({super.key});

  static Future<void> open(BuildContext context) =>
      SakuPage.open<void>(context, (_) => const SharedJoinPage());

  @override
  State<SharedJoinPage> createState() => _SharedJoinPageState();
}

class _SharedJoinPageState extends State<SharedJoinPage> {
  final _codeCtrl = TextEditingController();
  SharedInvite? _invite;
  String? _error;
  bool _isBusy = false;

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _isBusy = true;
      _error = null;
    });
    try {
      await action();
    } on SharedWalletFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _check() => _run(() async {
    final invite = await context.read<SharedWalletProvider>().lookUp(
      _codeCtrl.text,
    );
    if (!mounted) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _invite = invite);
  });

  Future<void> _join(SharedInvite invite) => _run(() async {
    final auth = context.read<AuthProvider>();
    await context.read<SharedWalletProvider>().join(
      invite,
      myName: auth.displayName,
      myPhotoUrl: auth.remotePhotoUrl,
    );
    if (!mounted) return;
    await SakuPage.replace<void>(
      context,
      (_) => SharedWalletPage(walletId: invite.walletId),
    );
  });

  @override
  Widget build(BuildContext context) {
    final invite = _invite;
    return SakuPage(
      title: 'Gabung Pakai Kode',
      footer: PillButton(
        label: invite == null ? 'Cek Kode' : 'Gabung',
        expand: true,
        isLoading: _isBusy,
        onPressed: _isBusy
            ? null
            : invite == null
            ? _check
            : () => _join(invite),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) ...[
            FormValidationBanner(message: _error),
            const SizedBox(height: 16),
          ],
          if (invite == null) ...[
            const Text(
              'Minta kode ke pemilik dompetnya, lalu isi atau tempel di sini.',
              style: _bodyStyle,
            ),
            const SizedBox(height: 18),
            FormGroup(
              children: [
                FormTextRow(
                  icon: Icons.key_rounded,
                  label: 'Kode Undangan',
                  hint: 'K7QM-2XHD',
                  controller: _codeCtrl,
                  textCapitalization: TextCapitalization.characters,
                  onChanged: () {
                    if (_error != null) setState(() => _error = null);
                  },
                ),
              ],
            ),
          ] else ...[
            const SizedBox(height: 8),
            const Center(
              child: RupiInteractiveMascot(
                width: 128,
                height: 112,
                mood: RupiMood.celebrating,
                enableSound: false,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              '${invite.ownerName} mengajakmu ke ${invite.walletName}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: SakuColors.ink,
                fontSize: 21,
                height: 1.25,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 18),
            _WhatOthersSee(walletName: invite.walletName),
          ],
        ],
      ),
    );
  }
}

/// Daftar anggota, undangan, dan pengaturan dompet bersama.
class SharedMembersPage extends StatelessWidget {
  const SharedMembersPage({super.key, required this.walletId});

  final String walletId;

  static Future<void> open(BuildContext context, String walletId) =>
      SakuPage.open<void>(
        context,
        (_) => SharedMembersPage(walletId: walletId),
      );

  Future<void> _attempt(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } on SharedWalletFailure catch (failure) {
      if (!context.mounted) return;
      SakuToast.warning(
        context,
        title: 'Belum berhasil',
        subtitle: failure.message,
      );
    }
  }

  Future<void> _remove(
    BuildContext context,
    SharedWalletModel wallet,
    SharedMember member,
  ) async {
    final confirmed = await confirmAction(
      context,
      title: 'Keluarkan ${member.name}?',
      message:
          '${member.name} tidak bisa lagi membuka ${wallet.name}. Catatan yang '
          'sudah dibuat tetap ada.',
      actionLabel: 'Keluarkan',
      isDestructive: true,
    );
    if (!confirmed || !context.mounted) return;
    await _attempt(
      context,
      () => context.read<SharedWalletProvider>().removeMember(
        wallet.id,
        member.id,
      ),
    );
  }

  Future<void> _leave(
    BuildContext context,
    SharedWalletModel wallet,
    String myId,
  ) async {
    final isAlone = wallet.memberIds.length == 1;
    final heir = wallet.activeMembers.where((m) => m.id != myId).firstOrNull;
    final confirmed = await confirmAction(
      context,
      title: isAlone ? 'Hapus ${wallet.name}?' : 'Keluar dari ${wallet.name}?',
      message: isAlone
          ? 'Dompet dan semua catatannya dihapus dan tidak bisa dikembalikan.'
          : wallet.ownerId == myId
          ? 'Dompet ini jadi milik ${heir!.name}. Catatanmu tetap ada, tapi '
                'kamu tidak bisa membukanya lagi.'
          : 'Catatanmu tetap ada, tapi kamu tidak bisa membukanya lagi tanpa '
                'undangan baru.',
      actionLabel: isAlone ? 'Hapus' : 'Keluar',
      isDestructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final navigator = Navigator.of(context);
    await _attempt(context, () async {
      await context.read<SharedWalletProvider>().leave(wallet.id);
      navigator.popUntil((route) => route.isFirst);
    });
  }

  @override
  Widget build(BuildContext context) {
    final shared = context.watch<SharedWalletProvider>();
    final wallet = shared.byId(walletId);
    final myId = shared.uid;
    if (wallet == null || myId == null) {
      return const SakuPage(title: 'Anggota', child: SizedBox.shrink());
    }
    final isOwner = wallet.ownerId == myId;
    final isAlone = wallet.memberIds.length == 1;

    return SakuPage(
      title: 'Anggota',
      footer: isOwner && !wallet.isFull
          ? PillButton(
              label: 'Undang Orang',
              icon: Icons.person_add_alt_1_outlined,
              expand: true,
              onPressed: () => SharedInvitePage.open(context, wallet.id),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FormGroup(
            indent: 68,
            children: [
              for (final member in wallet.activeMembers)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 11, 8, 11),
                  child: Row(
                    children: [
                      UserAvatar(
                        displayName: member.name,
                        remotePhotoUrl: member.photoUrl,
                        size: 40,
                        subtle: true,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              member.id == myId
                                  ? '${member.name} (kamu)'
                                  : member.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: SakuColors.ink,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              member.id == wallet.ownerId
                                  ? 'Pemilik'
                                  : 'Anggota',
                              style: const TextStyle(
                                color: SakuColors.inkMuted,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (isOwner && member.id != myId)
                        TextButton(
                          onPressed: () => _remove(context, wallet, member),
                          child: const Text(
                            'Keluarkan',
                            style: TextStyle(color: SakuColors.danger),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          _WhatOthersSee(walletName: wallet.name),
          const SizedBox(height: 26),
          FormGroup(
            children: [
              if (isOwner)
                SettingsRow(
                  icon: Icons.edit_outlined,
                  title: 'Nama dan warna',
                  value: wallet.name,
                  onTap: () =>
                      SharedWalletFormPage.open(context, wallet: wallet),
                ),
              SettingsRow(
                icon: isAlone
                    ? Icons.delete_outline_rounded
                    : Icons.logout_rounded,
                title: isAlone ? 'Hapus dompet' : 'Keluar dari dompet',
                onTap: () => _leave(context, wallet, myId),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
