import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/rupopi_assets.dart';

import '../../data/entrusted_fund_model.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/finance_provider.dart';
import 'success_confirmation_overlay.dart';

/// "Uang Titipan" section inside Perencanaan: earmarks funds held in user's
/// wallets that belong to roommates, group cash, events, or family errands so
/// Safe-to-Spend never accidentally counts them as personal spending money.
class EntrustedFundsSection extends StatelessWidget {
  const EntrustedFundsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final funds = provider.entrustedFunds;
    final walletsById = provider.walletsById;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Uang Titipan',
                style: TextStyle(
                  color: SakuColors.ink,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            PillButton(
              label: 'Catat Titipan',
              icon: Icons.add_rounded,
              variant: PillButtonVariant.darkSolid,
              compact: true,
              onPressed: () => _openAddEntrustedSheet(context),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Info banner showing total entrusted held
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: SakuColors.pastelLavender.withValues(alpha: 0.42),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(
                  RupopiAssets.featTitipan,
                  width: 40,
                  height: 40,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Dititipkan Aktif: ${SakuFormatters.rupiah(provider.totalEntrustedHeld)}',
                      style: const TextStyle(
                        color: SakuColors.ink,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Tetap tampil di saldo rekening, tapi dikecualikan dari Sisa Aman belanja & statistik pribadi.',
                      style: TextStyle(
                        color: SakuColors.inkSecondary,
                        fontSize: 11.5,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        if (funds.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 12),
            child: Center(
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.asset(
                      RupopiAssets.featTitipan,
                      width: 54,
                      height: 54,
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Belum ada catatan uang titipan.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: SakuColors.ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Tandai patungan kos, uang kas, dana acara, atau titipan belanja agar tidak tercampur saldo pribadimu.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: SakuColors.inkMuted,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          ...funds.map(
            (fund) => EntrustedFundCard(
              fund: fund,
              walletName: walletsById[fund.walletId]?.name ?? 'Dompet',
              onRelease: () => _openReleaseSheet(context, fund),
              onDelete: () => provider.deleteEntrustedFund(fund.id),
            ),
          ),
      ],
    );
  }

  void _openAddEntrustedSheet(BuildContext context) {
    final provider = context.read<FinanceProvider>();
    final wallets = provider.wallets;
    if (wallets.isEmpty) return;

    final titleCtrl = TextEditingController();
    final ownerCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    var selectedWalletId = wallets.first.id;
    var selectedPurpose = EntrustedPurpose.sharedBill;
    var addToBalance = true;
    String? titleError;
    String? amountError;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakuColors.surface,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  14,
                  20,
                  20 + MediaQuery.of(ctx).viewInsets.bottom,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SheetHandle(),
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.asset(
                              RupopiAssets.featTitipan,
                              width: 38,
                              height: 38,
                              fit: BoxFit.cover,
                              filterQuality: FilterQuality.medium,
                            ),
                          ),
                          const SizedBox(width: 11),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Catat Uang Titipan',
                                  style: TextStyle(
                                    color: SakuColors.ink,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Tandai saldo milik orang lain agar sisa belanjamu tetap jujur.',
                                  style: TextStyle(
                                    color: SakuColors.inkMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      AppTextField(
                        controller: titleCtrl,
                        label: 'Tujuan Titipan',
                        hint: 'Patungan Kos, Uang Kas, Titipan Belanja...',
                        prefixIcon: Icons.label_outline_rounded,
                        errorText: titleError,
                        onChanged: (_) {
                          if (titleError != null) {
                            setModalState(() => titleError = null);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      AppTextField(
                        controller: ownerCtrl,
                        label: 'Dari Siapa / Kelompok',
                        hint: 'Budi, Ibu, Panitia Acara...',
                        prefixIcon: Icons.person_outline_rounded,
                      ),
                      const SizedBox(height: 12),
                      AppTextField(
                        controller: amountCtrl,
                        label: 'Nominal Titipan (Rp)',
                        hint: '180.000',
                        prefixIcon: Icons.payments_outlined,
                        isCurrency: true,
                        errorText: amountError,
                        onChanged: (_) {
                          if (amountError != null) {
                            setModalState(() => amountError = null);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Kategori Titipan',
                        style: TextStyle(
                          color: SakuColors.inkMuted,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: EntrustedPurpose.values.map((p) {
                          final isSel = p == selectedPurpose;
                          return GestureDetector(
                            onTap: () =>
                                setModalState(() => selectedPurpose = p),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: isSel
                                    ? SakuColors.ink
                                    : SakuColors.softSurface,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                p.label,
                                style: TextStyle(
                                  color: isSel ? Colors.white : SakuColors.ink,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Disimpan di Dompet',
                        style: TextStyle(
                          color: SakuColors.inkMuted,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: wallets.map((w) {
                          final isSel = w.id == selectedWalletId;
                          return GestureDetector(
                            onTap: () =>
                                setModalState(() => selectedWalletId = w.id),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: isSel
                                    ? SakuColors.lime
                                    : SakuColors.softSurface,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                w.name,
                                style: const TextStyle(
                                  color: SakuColors.ink,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Tambahkan ke saldo dompet sekarang',
                          style: TextStyle(
                            color: SakuColors.ink,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: const Text(
                          'Matikan jika uangnya sudah terlanjur ada di saldo rekening saat ini.',
                          style: TextStyle(
                            color: SakuColors.inkMuted,
                            fontSize: 11.5,
                          ),
                        ),
                        value: addToBalance,
                        onChanged: (v) =>
                            setModalState(() => addToBalance = v),
                      ),
                      const SizedBox(height: 8),
                      AppTextField(
                        controller: noteCtrl,
                        label: 'Catatan (opsional)',
                        hint: 'Untuk bayar kos tanggal 15',
                        prefixIcon: Icons.notes_rounded,
                      ),
                      const SizedBox(height: 16),
                      PillButton(
                        label: 'Simpan Uang Titipan',
                        variant: PillButtonVariant.darkSolid,
                        expand: true,
                        onPressed: () async {
                          final amt =
                              SakuFormatters.parseRupiahInput(amountCtrl.text);
                          final missingTitle = titleCtrl.text.trim().isEmpty;
                          final missingAmt = amt <= 0;
                          if (missingTitle || missingAmt) {
                            setModalState(() {
                              titleError = missingTitle
                                  ? 'Tujuan titipan perlu diisi'
                                  : null;
                              amountError = missingAmt
                                  ? 'Nominal titipan perlu diisi'
                                  : null;
                            });
                            SakuToast.warning(
                              ctx,
                              title: missingTitle && missingAmt
                                  ? 'Lengkapi data titipan'
                                  : missingTitle
                                      ? 'Tujuan titipan perlu diisi'
                                      : 'Nominal titipan perlu diisi',
                              subtitle: missingTitle && missingAmt
                                  ? 'Tujuan titipan dan nominal wajib diisi.'
                                  : missingTitle
                                      ? 'Tulis tujuan uang titipan terlebih dahulu.'
                                      : 'Masukkan nominal titipan lebih dari Rp 0.',
                            );
                            return;
                          }
                          final createdTitle = titleCtrl.text.trim();
                          await provider.addEntrustedFund(
                            walletId: selectedWalletId,
                            title: createdTitle,
                            ownerName: ownerCtrl.text.trim(),
                            purpose: selectedPurpose,
                            amount: amt,
                            addToWalletBalance: addToBalance,
                            note: noteCtrl.text.trim().isEmpty
                                ? null
                                : noteCtrl.text.trim(),
                          );
                          if (!ctx.mounted) return;
                          Navigator.of(ctx).pop();
                          if (context.mounted) {
                            SakuToast.show(
                              context,
                              title: 'Uang Titipan Ditandai',
                              subtitle:
                                  '$createdTitle - ${SakuFormatters.rupiah(amt)}',
                              icon: Icons.handshake_outlined,
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openReleaseSheet(BuildContext context, EntrustedFundModel fund) {
    final provider = context.read<FinanceProvider>();
    final amountCtrl = TextEditingController(
      text: SakuFormatters.formatPlainNumber(fund.remainingAmount),
    );
    var deductWallet = true;
    String? amountError;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakuColors.surface,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  14,
                  20,
                  20 + MediaQuery.of(ctx).viewInsets.bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SheetHandle(),
                    Row(
                      children: [
                        CategoryAvatar(
                          icon: fund.purpose.icon,
                          color: SakuColors.cardViolet,
                          assetPath: fund.purpose.assetPath,
                          size: 38,
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Cairkan ${fund.title}',
                                style: const TextStyle(
                                  color: SakuColors.ink,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Dari ${fund.ownerName} - Sisa ${SakuFormatters.rupiah(fund.remainingAmount)}',
                                style: const TextStyle(
                                  color: SakuColors.inkMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    AppTextField(
                      controller: amountCtrl,
                      label: 'Nominal yang Diteruskan / Dibayarkan (Rp)',
                      hint: SakuFormatters.formatPlainNumber(
                        fund.remainingAmount,
                      ),
                      prefixIcon: Icons.payments_outlined,
                      isCurrency: true,
                      errorText: amountError,
                      onChanged: (_) {
                        if (amountError != null) {
                          setModalState(() => amountError = null);
                        }
                      },
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Potong saldo dompet terkait',
                        style: TextStyle(
                          color: SakuColors.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: const Text(
                        'Dicatat sebagai pencairan titipan (tidak masuk pengeluaran pribadi).',
                        style: TextStyle(
                          color: SakuColors.inkMuted,
                          fontSize: 11.5,
                        ),
                      ),
                      value: deductWallet,
                      onChanged: (v) => setModalState(() => deductWallet = v),
                    ),
                    const SizedBox(height: 14),
                    PillButton(
                      label: 'Konfirmasi Pencairan',
                      icon: Icons.check_circle_rounded,
                      variant: PillButtonVariant.darkSolid,
                      expand: true,
                      onPressed: () async {
                        final amt =
                            SakuFormatters.parseRupiahInput(amountCtrl.text);
                        if (amt <= 0) {
                          setModalState(
                            () => amountError = 'Nominal pencairan perlu diisi',
                          );
                          SakuToast.warning(
                            ctx,
                            title: 'Nominal pencairan perlu diisi',
                            subtitle: 'Masukkan nominal lebih dari Rp 0.',
                          );
                          return;
                        }
                        await provider.releaseEntrustedFund(
                          id: fund.id,
                          customAmount: amt,
                          deductWalletBalance: deductWallet,
                        );
                        if (!ctx.mounted) return;
                        Navigator.of(ctx).pop();
                        if (context.mounted) {
                          await SuccessConfirmationOverlay.show(
                            context,
                            amount: amt,
                            title: 'Titipan Diteruskan',
                            subtitle: '${fund.title} - ${fund.ownerName}',
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
