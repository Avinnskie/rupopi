import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

import '../../data/wallet_preset.dart';
import '../../data/wallet_setup_draft.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/wallet_setup_controller.dart';
import 'wallet_name_page.dart';

/// Memilih beberapa dompet sekaligus.
class WalletChoiceView extends StatelessWidget {
  const WalletChoiceView({super.key, required this.controller});

  static const _columns = 3;
  static const _gap = 10.0;

  final WalletSetupController controller;

  void _add(BuildContext context, WalletPreset preset, {String? name}) {
    if (controller.add(preset, name: name)) return;
    SakuToast.warning(
      context,
      title: 'Sudah ${WalletSetupDraft.maxWallets} dompet',
      subtitle: 'Sisanya bisa ditambah nanti dari tab Dompet.',
    );
  }

  Future<void> _addNamed(BuildContext context, WalletPreset preset) async {
    final result = await WalletNamePage.open(
      context,
      title: preset.label,
      preset: preset,
    );
    if (result == null || !context.mounted) return;
    _add(context, preset, name: result.name);
  }

  /// Nama yang sudah diketik tidak langsung hilang kalau kartunya tersentuh.
  Future<void> _editNamed(BuildContext context, WalletDraft wallet) =>
      editWalletName(context, controller, wallet);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final draft = controller.draft;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final group in WalletPresetGroup.values) ...[
              if (group.index > 0) const SizedBox(height: 22),
              FieldLabel(group.label),
              LayoutBuilder(
                builder: (context, constraints) {
                  final width =
                      (constraints.maxWidth - _gap * (_columns - 1)) / _columns;
                  final presets = WalletPreset.values.where(
                    (p) => p.group == group,
                  );
                  return Wrap(
                    spacing: _gap,
                    runSpacing: _gap,
                    children: [
                      for (final preset in presets)
                        if (!preset.needsName)
                          _WalletTile(
                            width: width,
                            label: preset.label,
                            color: preset.color,
                            count: draft.of(preset).length,
                            onTap: () => draft.of(preset).isEmpty
                                ? _add(context, preset)
                                : controller.remove(draft.of(preset).last),
                            onAddAnother: () => _add(context, preset),
                          )
                        else ...[
                          for (final wallet in draft.of(preset))
                            _WalletTile(
                              width: width,
                              label: wallet.name,
                              color: preset.color,
                              count: 1,
                              onTap: () => _editNamed(context, wallet),
                            ),
                          _AddTile(
                            width: width,
                            label: preset.label,
                            onTap: () => _addNamed(context, preset),
                          ),
                        ],
                    ],
                  );
                },
              ),
            ],
          ],
        );
      },
    );
  }
}

const _tilePadding = EdgeInsets.fromLTRB(6, 14, 6, 11);
const _tileMinHeight = 98.0;

TextStyle _tileText({required bool isOn}) => TextStyle(
  color: isOn ? SakuColors.ink : SakuColors.inkSecondary,
  fontSize: 13,
  fontWeight: FontWeight.w700,
  height: 1.2,
);

class _WalletTile extends StatelessWidget {
  const _WalletTile({
    required this.width,
    required this.label,
    required this.color,
    required this.count,
    required this.onTap,
    this.onAddAnother,
  });

  final double width;
  final String label;
  final Color color;
  final int count;
  final VoidCallback onTap;

  /// Menambah rekening lain dari bank yang sama.
  final VoidCallback? onAddAnother;

  @override
  Widget build(BuildContext context) {
    final isOn = count > 0;
    return SizedBox(
      width: width,
      child: Stack(
        children: [
          Semantics(
            button: true,
            selected: isOn,
            label: count > 1 ? '$label, $count dompet dipilih' : label,
            excludeSemantics: true,
            onTap: onTap,
            child: BouncyTap(
              scaleDown: 0.96,
              onTap: onTap,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: width,
                constraints: const BoxConstraints(minHeight: _tileMinHeight),
                padding: _tilePadding,
                decoration: BoxDecoration(
                  color: isOn ? SakuColors.rupiSoft : SakuColors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isOn ? SakuColors.ink : SakuColors.border,
                    width: isOn ? 1.6 : 1,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    WalletBuddy(color: color, isAwake: isOn),
                    const SizedBox(height: 9),
                    Text(
                      count > 1 ? '$label ($count)' : label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: _tileText(isOn: isOn),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (isOn && onAddAnother != null)
            Positioned(
              top: 0,
              right: 0,
              child: Semantics(
                button: true,
                label: 'Tambah $label satu lagi',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onAddAnother,
                  child: SizedBox.square(
                    dimension: 44,
                    child: Center(
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: const BoxDecoration(
                          color: SakuColors.inkFill,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.add_rounded,
                          size: 17,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Dompet yang namanya diketik sendiri.
class _AddTile extends StatelessWidget {
  const _AddTile({
    required this.width,
    required this.label,
    required this.onTap,
  });

  final double width;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: BouncyTap(
        scaleDown: 0.96,
        onTap: onTap,
        child: Container(
          width: width,
          constraints: const BoxConstraints(minHeight: _tileMinHeight),
          padding: _tilePadding,
          decoration: BoxDecoration(
            color: SakuColors.softSurface,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                height: 38,
                child: Icon(
                  Icons.add_rounded,
                  size: 26,
                  color: SakuColors.inkSecondary,
                ),
              ),
              const SizedBox(height: 9),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: _tileText(isOn: false),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
