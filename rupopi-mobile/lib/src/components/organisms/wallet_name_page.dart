import 'package:flutter/material.dart';

import '../../data/wallet_preset.dart';
import '../../data/wallet_setup_draft.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/wallet_setup_controller.dart';

/// Nama satu dompet. Dipakai untuk dompet di luar pilihan yang tersedia, dan
/// untuk mengganti nama.
class WalletNamePage extends StatefulWidget {
  const WalletNamePage({
    super.key,
    required this.title,
    required this.preset,
    this.initialName = '',
    this.canRemove = false,
  });

  final String title;
  final WalletPreset preset;
  final String initialName;
  final bool canRemove;

  /// Null kalau batal. `name` null berarti dompetnya tidak jadi dipakai.
  static Future<({String? name})?> open(
    BuildContext context, {
    required String title,
    required WalletPreset preset,
    String initialName = '',
    bool canRemove = false,
  }) => SakuPage.open(
    context,
    (_) => WalletNamePage(
      title: title,
      preset: preset,
      initialName: initialName,
      canRemove: canRemove,
    ),
  );

  @override
  State<WalletNamePage> createState() => _WalletNamePageState();
}

class _WalletNamePageState extends State<WalletNamePage> {
  late final _name = TextEditingController(text: widget.initialName);
  String? _error;

  String get _hint => switch (widget.preset.group) {
    WalletPresetGroup.bank => 'BSI, CIMB, BTN...',
    WalletPresetGroup.ewallet => 'LinkAja, i.saku...',
    WalletPresetGroup.other => 'Celengan, uang kos...',
  };

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    final error = name.isEmpty
        ? 'Namanya perlu diisi'
        : name.length > WalletSetupDraft.maxNameLength
        ? 'Paling panjang ${WalletSetupDraft.maxNameLength} huruf'
        : null;
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop((name: name));
  }

  @override
  Widget build(BuildContext context) {
    return SakuPage(
      title: widget.title,
      footer: PillButton(
        label: 'Simpan Nama',
        expand: true,
        onPressed: _submit,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 10),
          Center(child: WalletBuddy(color: widget.preset.color, size: 72)),
          const SizedBox(height: 22),
          FormGroup(
            children: [
              FormTextRow(
                icon: Icons.edit_outlined,
                label: 'Nama dompet',
                hint: _hint,
                controller: _name,
                errorText: _error,
                autofocus: true,
                onChanged: () => setState(() => _error = null),
                textCapitalization: TextCapitalization.words,
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Cukup nama panggilannya. Nomor rekening tidak perlu ditulis.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, height: 1.4),
          ),
          if (widget.canRemove) ...[
            const SizedBox(height: 18),
            TextButton(
              onPressed: () => Navigator.of(context).pop((name: null)),
              child: const Text('Tidak jadi pakai dompet ini'),
            ),
          ],
        ],
      ),
    );
  }
}

/// Mengganti nama satu dompet yang sedang disiapkan, atau membatalkannya.
Future<void> editWalletName(
  BuildContext context,
  WalletSetupController controller,
  WalletDraft wallet,
) async {
  final result = await WalletNamePage.open(
    context,
    title: 'Ganti Nama',
    preset: wallet.preset,
    initialName: wallet.name,
    canRemove: true,
  );
  if (result == null) return;
  final name = result.name;
  name == null ? controller.remove(wallet) : controller.rename(wallet, name);
}
