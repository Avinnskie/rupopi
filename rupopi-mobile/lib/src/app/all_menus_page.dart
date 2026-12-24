import 'package:flutter/material.dart';

import '../components/templates/index.dart';

class AllMenusPage extends StatelessWidget {
  const AllMenusPage({
    super.key,
    required this.onIsiSaldo,
    required this.onCatat,
    required this.onTransfer,
    required this.onPindaiStruk,
    this.onCatatSuara,
    required this.onOpenPlanningTab,
    required this.onCobaDulu,
    required this.onSusunUlang,
    required this.onPengingat,
    required this.onDompet,
    required this.onRiwayat,
    required this.onInsight,
    required this.onProfil,
  });

  final VoidCallback onIsiSaldo;
  final VoidCallback onCatat;
  final VoidCallback onTransfer;
  final VoidCallback onPindaiStruk;
  final VoidCallback? onCatatSuara;
  final ValueChanged<PlanningTab> onOpenPlanningTab;
  final VoidCallback onCobaDulu;
  final VoidCallback onSusunUlang;
  final VoidCallback onPengingat;
  final VoidCallback onDompet;
  final VoidCallback onRiwayat;
  final VoidCallback onInsight;
  final VoidCallback onProfil;

  static Future<void> open(
    BuildContext context, {
    required VoidCallback onIsiSaldo,
    required VoidCallback onCatat,
    required VoidCallback onTransfer,
    required VoidCallback onPindaiStruk,
    VoidCallback? onCatatSuara,
    required ValueChanged<PlanningTab> onOpenPlanningTab,
    required VoidCallback onCobaDulu,
    required VoidCallback onSusunUlang,
    required VoidCallback onPengingat,
    required VoidCallback onDompet,
    required VoidCallback onRiwayat,
    required VoidCallback onInsight,
    required VoidCallback onProfil,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => AllMenusPage(
          onIsiSaldo: onIsiSaldo,
          onCatat: onCatat,
          onTransfer: onTransfer,
          onPindaiStruk: onPindaiStruk,
          onCatatSuara: onCatatSuara,
          onOpenPlanningTab: onOpenPlanningTab,
          onCobaDulu: onCobaDulu,
          onSusunUlang: onSusunUlang,
          onPengingat: onPengingat,
          onDompet: onDompet,
          onRiwayat: onRiwayat,
          onInsight: onInsight,
          onProfil: onProfil,
        ),
      ),
    );
  }

  void _popThen(BuildContext context, VoidCallback action) {
    Navigator.of(context).pop();
    action();
  }

  @override
  Widget build(BuildContext context) {
    final sections = AllMenusFactory.buildSections(
      onIsiSaldo: () => _popThen(context, onIsiSaldo),
      onCatat: () => _popThen(context, onCatat),
      onTransfer: () => _popThen(context, onTransfer),
      onPindaiStruk: () => _popThen(context, onPindaiStruk),
      onCatatSuara: onCatatSuara == null
          ? null
          : () => _popThen(context, onCatatSuara!),
      onTabungan: () =>
          _popThen(context, () => onOpenPlanningTab(PlanningTab.savings)),
      onNabung: () =>
          _popThen(context, () => onOpenPlanningTab(PlanningTab.savings)),
      onCobaDulu: () => _popThen(context, onCobaDulu),
      onSusunUlang: () => _popThen(context, onSusunUlang),
      onTargetBaru: () =>
          _popThen(context, () => onOpenPlanningTab(PlanningTab.savings)),
      onSisaAman: () =>
          _popThen(context, () => onOpenPlanningTab(PlanningTab.savings)),
      onBudget: () =>
          _popThen(context, () => onOpenPlanningTab(PlanningTab.budgets)),
      onTagihan: () =>
          _popThen(context, () => onOpenPlanningTab(PlanningTab.bills)),
      onTitipan: () =>
          _popThen(context, () => onOpenPlanningTab(PlanningTab.entrusted)),
      onPengingat: () => _popThen(context, onPengingat),
      onDompet: () => _popThen(context, onDompet),
      onRiwayat: () => _popThen(context, onRiwayat),
      onInsight: () => _popThen(context, onInsight),
      onProfil: () => _popThen(context, onProfil),
    );

    return AllMenusTemplate(sections: sections);
  }
}
