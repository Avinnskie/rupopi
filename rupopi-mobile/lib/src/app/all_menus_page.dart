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
    this.onSplitBill,
    this.onAutoCaptureNotif,
    required this.onOpenPlanningTab,
    required this.onCobaDulu,
    required this.onSusunUlang,
    required this.onTargetBaru,
    required this.onPengingat,
    required this.onDompet,
    required this.onRiwayat,
    required this.onInsight,
    required this.onProfil,
  });

  final VoidCallback onIsiSaldo;
  final VoidCallback onCatat;
  final VoidCallback onTransfer;

  /// Kosong kalau fiturnya tidak ada, misalnya di versi web.
  final VoidCallback? onPindaiStruk;
  final VoidCallback? onCatatSuara;
  final VoidCallback? onSplitBill;
  final VoidCallback? onAutoCaptureNotif;
  final ValueChanged<PlanningTab> onOpenPlanningTab;
  final VoidCallback onCobaDulu;
  final VoidCallback onSusunUlang;
  final VoidCallback onTargetBaru;
  final VoidCallback? onPengingat;
  final VoidCallback onDompet;
  final VoidCallback onRiwayat;
  final VoidCallback onInsight;
  final VoidCallback onProfil;

  static Future<void> open(
    BuildContext context, {
    required VoidCallback onIsiSaldo,
    required VoidCallback onCatat,
    required VoidCallback onTransfer,
    required VoidCallback? onPindaiStruk,
    VoidCallback? onCatatSuara,
    VoidCallback? onSplitBill,
    VoidCallback? onAutoCaptureNotif,
    required ValueChanged<PlanningTab> onOpenPlanningTab,
    required VoidCallback onCobaDulu,
    required VoidCallback onSusunUlang,
    required VoidCallback onTargetBaru,
    required VoidCallback? onPengingat,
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
          onSplitBill: onSplitBill,
          onAutoCaptureNotif: onAutoCaptureNotif,
          onOpenPlanningTab: onOpenPlanningTab,
          onCobaDulu: onCobaDulu,
          onSusunUlang: onSusunUlang,
          onTargetBaru: onTargetBaru,
          onPengingat: onPengingat,
          onDompet: onDompet,
          onRiwayat: onRiwayat,
          onInsight: onInsight,
          onProfil: onProfil,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Setiap fitur dibuka di atas menu ini, jadi tombol kembali pulang ke
    // sini. Pindah tab diurus pemanggilnya, yang menutup menu lebih dulu.
    void openPlanning(PlanningTab tab) => onOpenPlanningTab(tab);

    return AllMenusTemplate(
      sections: AllMenusFactory.buildSections(
        onIsiSaldo: onIsiSaldo,
        onCatat: onCatat,
        onTransfer: onTransfer,
        onPindaiStruk: onPindaiStruk,
        onCatatSuara: onCatatSuara,
        onSplitBill: onSplitBill,
        onAutoCaptureNotif: onAutoCaptureNotif,
        onTabungan: () => openPlanning(PlanningTab.savings),
        onNabung: () => openPlanning(PlanningTab.savings),
        onCobaDulu: onCobaDulu,
        onSusunUlang: onSusunUlang,
        onTargetBaru: onTargetBaru,
        onSisaAman: () => openPlanning(PlanningTab.savings),
        onBudget: () => openPlanning(PlanningTab.budgets),
        onTagihan: () => openPlanning(PlanningTab.bills),
        onTitipan: () => openPlanning(PlanningTab.entrusted),
        onPengingat: onPengingat,
        onDompet: onDompet,
        onRiwayat: onRiwayat,
        onInsight: onInsight,
        onProfil: onProfil,
      ),
    );
  }
}
